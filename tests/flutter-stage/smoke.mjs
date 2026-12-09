import assert from 'node:assert/strict';
import {mkdtemp,writeFile,rm,mkdir} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {chromium} from '@playwright/test';
import {createClient} from '@libsql/client';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {fixture} from '../../src/lib/server/fixtures.mjs';
import {validateSubmission} from '../../src/lib/server/validation.ts';
import {submit} from '../../src/lib/server/submission-store.ts';
import {moderate} from '../../src/lib/server/store.ts';
import {checkSafety,localHost,startFlutterStage} from '../../scripts/flutter-stage.mjs';

const temp=await mkdtemp(join(tmpdir(),'tacet-guard-test-'));
try{
  assert.throws(()=>checkSafety({TURSO_DATABASE_URL:'libsql://production.invalid'},temp));
  assert.throws(()=>checkSafety({TURSO_AUTH_TOKEN:'not-a-real-token'},temp));
  assert.throws(()=>checkSafety({MODERATOR_TOKEN:'not-a-real-token'},temp));
  assert.throws(()=>checkSafety({VERCEL:'1'},temp));
  await writeFile(join(temp,'.env.local'),'TURSO_DATABASE_URL=ignored');
  assert.throws(()=>checkSafety({},temp));
}finally{await rm(temp,{recursive:true,force:true});}
assert.equal(localHost('8.8.8.8'),false);
assert.equal(localHost('0.0.0.0'),false);
assert.equal(localHost('192.168.1.2'),true);
const stage=await startFlutterStage();
let browser;
try{
  const api=(path,init={})=>fetch(stage.origin+path,{...init,redirect:'error'});
  const health=await api('/api/health');
  assert.equal(health.status,200);
  assert.equal(health.headers.get('x-tacet-environment'),'isolated-local');
  assert.equal((await health.json()).database,'ready');
  for(const path of ['/api/public/home','/api/public/players','/api/public/builds','/api/public/leaderboards','/api/public/game-catalog','/api/hall-of-fame']){
    const result=await api(path);assert.equal(result.status,200,path+': '+await result.clone().text());
    assert.equal(result.headers.get('x-tacet-environment'),'isolated-local');
    assert.equal(typeof await result.json(),'object');
  }
  const auth={Authorization:'Bearer '+stage.token,'Content-Type':'application/json'};
  assert.equal((await api('/api/moderation')).status,401);
  assert.equal((await api('/api/admin/medal-eligibility')).status,401);
  assert.equal((await api('/api/hall-of-fame/discord-sync',{method:'POST'})).status,403);
  assert.equal((await api('/api/submissions',{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'})).status,400);
  assert.equal((await api('/api/scan/identities',{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'})).status,400);
  const eligibility=await api('/api/admin/medal-eligibility',{headers:auth});
  assert.equal(eligibility.status,200);
  const list=(await eligibility.json()).characters;
  assert.ok(list.length);
  const character=list[0];
  const body=JSON.stringify({character:character.name,eligible:!character.eligible});
  assert.equal((await api('/api/admin/medal-eligibility',{method:'POST',headers:{...auth,Origin:'https://production.invalid'},body})).status,403);
  assert.equal((await api('/api/admin/medal-eligibility',{method:'POST',headers:{...auth,Origin:stage.origin},body})).status,200);
  const db=createClient({url:'file:'+stage.dbPath});
  try{
    const r=await db.execute({sql:'SELECT value FROM app_settings WHERE key=?',args:['medal-eligibility:'+character.name]});
    assert.equal(String(r.rows[0]?.value),String(!character.eligible));
  }finally{db.close();}
  console.log('PASS: real isolated APIs, public reads, authentication, invalid scanner/submission rejection, cross-origin protection, authorized isolated database mutation');
  // Seed a synthetic approved but unranked record using the real store.
  // This DB belongs to the temporary staging process; no production connection.
  const fixtureDb=createClient({url:'file:'+stage.dbPath});
  let fixtureId;
  try {
    const result=await submit(validateSubmission(fixture()),fixtureDb);
    fixtureId=result.id;
    await moderate(fixtureId,'approved','CI test moderator','Explicit unranked synthetic API fixture',true,fixtureDb,true);
  } finally { fixtureDb.close(); }
  const approvedStatus=await api('/api/public/submission-status/'+fixtureId);
  assert.equal(approvedStatus.status,200,'Approved unranked submission status must be available');
  assert.deepEqual(await approvedStatus.json(),{status:'approved',rankReady:false});
  const unknownStatus=await api('/api/public/submission-status/00000000-0000-4000-8000-000000000000');
  assert.equal(unknownStatus.status,404);
  console.log('PASS: submission status HTTP contract for approved unranked and unknown IDs');
  const live=spawn('flutter',['test','--reporter','expanded','test/live_api_contract_test.dart'],{
    cwd:'flutter_app',stdio:'inherit',env:{...process.env,
      TACET_LIVE_TEST_ORIGIN:stage.origin,TACET_LIVE_TEST_TOKEN:stage.token,TACET_LIVE_TEST_BUILD:fixtureId},
  });
  const [code]=await once(live,'exit');
  assert.equal(code,0,'Dart live API contract tests failed');
  console.log('PASS: Dart typed repositories against real isolated API, synthetic record, unranked score, staff authentication and pagination');
  browser=await chromium.launch({headless:true});
  for(const {viewport,locale,path} of [
    {viewport:{width:1440,height:900},locale:'en-US',path:'/'},
    {viewport:{width:390,height:844},locale:'en-PH',path:'/profiles?search=Test%20Rover'},
    {viewport:{width:768,height:1024},locale:'en-US',path:'/hall-of-fame'},
  ]){
    // Chromium must expose valid BCP 47 language tags to Flutter's web engine.
    // Explicit per-context locales avoid inheriting non-browser POSIX locales.
    const page=await browser.newPage({viewport,locale,serviceWorkers:'block'});
    const diagnostics=[];
    const record=(kind,message)=>{const line=kind+': '+message;diagnostics.push(line);console.log(line);};
    page.on('console',m=>record('console/'+m.type(),m.text()));
    let rejectStartup;
    const startupError=new Promise((_,reject)=>{rejectStartup=reject;});
    // Attach a rejection handler immediately; the startup race below will
    // still fail on the original rejection and retain diagnostics.
    startupError.catch(()=>{});
    page.on('pageerror',e=>{record('pageerror',e.stack||e.message);rejectStartup(e);});
    page.on('requestfailed',r=>record('requestfailed',r.url()+' '+r.failure()?.errorText));
    page.on('response',r=>{if(r.status()>=400)record('HTTP '+r.status(),r.url());});
    await page.route('**/*',async route=>{
      const url=new URL(route.request().url());
      if(url.origin===stage.origin||['data:','blob:','about:'].includes(url.protocol)){
        await route.continue();return;
      }
      record('external resource blocked',url.href);
      await route.abort('blockedbyclient');
    });
    try{
      const browserLocale=await page.evaluate(()=>({
        language:navigator.language,
        languages:[...navigator.languages],
        canonical:Intl.getCanonicalLocales([...navigator.languages]),
      }));
      record('browser locale',JSON.stringify(browserLocale));
      assert.equal(browserLocale.language,locale);
      assert.ok(browserLocale.canonical.length>0);
      const responsePromise=page.waitForResponse(r=>r.url()===stage.origin+'/api/health',{timeout:90000});
      const homePromise=page.waitForResponse(r=>new URL(r.url()).pathname==='/api/public/home'&&new URL(r.url()).origin===stage.origin,{timeout:90000});
      // Await navigation and the actual Flutter request together, so a rejected
      // response waiter cannot become an unhandled promise on navigation errors.
      const [,response,homeResponse]=await Promise.race([Promise.all([page.goto(stage.origin+path,{waitUntil:'domcontentloaded'}),responsePromise,homePromise]),startupError]);
      assert.equal(homeResponse.status(),200);
      assert.equal(homeResponse.headers()['x-tacet-environment'],'isolated-local');
      assert.equal(response.status(),200);
      assert.equal(response.headers()['x-tacet-environment'],'isolated-local');
      // HTTP headers alone are not sufficient. Use Flutter's existing
      // accessibility opt-in and wait for the app's real typed-read state.
      // This avoids CDP response-body retention being treated as app failure.
      // Health + Home JSON contracts are independently verified above by Dart.
      const semantics=page.locator('flt-semantics-placeholder, [flt-semantics-identifier="staging-status"]');
      await semantics.first().waitFor({state:'attached',timeout:15000});
      const enable=page.locator('flt-semantics-placeholder');
      if(await enable.count())await enable.first().dispatchEvent('click');
      const ready=page.locator('[flt-semantics-identifier="staging-status"][aria-label="Staging database ready"]');
      await Promise.race([ready.waitFor({state:'attached',timeout:30000}),startupError]);
      record('application state','Staging database ready (typed health and Home decoded)');
      const actualUrl=new URL(page.url());
      const expectedUrl=new URL(path,stage.origin);
      assert.equal(actualUrl.origin,expectedUrl.origin);
      assert.equal(actualUrl.pathname,expectedUrl.pathname);
      assert.equal(actualUrl.hash,expectedUrl.hash);
      // GoRouter may canonicalize a space from %20 to +. Compare decoded
      // key/value pairs, retaining duplicate parameters and their value order.
      actualUrl.searchParams.sort();
      expectedUrl.searchParams.sort();
      assert.deepEqual([...actualUrl.searchParams],[...expectedUrl.searchParams]);
      record('route verified',actualUrl.pathname+'?'+actualUrl.searchParams.toString());
      await page.locator('flt-glass-pane').waitFor({state:'attached',timeout:15000});
      // Capture the actual compiled shell for visual review, not a design mock.
      await mkdir('flutter-stage-screenshots',{recursive:true});
      await page.screenshot({path:'flutter-stage-screenshots/shell-'+viewport.width+'.png',timeout:15000});
      console.log('PASS: compiled Flutter Web health request at '+viewport.width+'px / '+locale+' / '+path+' (local resources only)');
    }catch(error){
      await mkdir('flutter-stage-diagnostics',{recursive:true});
      const rendered=await page.locator('[flt-semantics-identifier="staging-status"]').getAttribute('aria-label',{timeout:1000}).catch(()=>null);
      await writeFile('flutter-stage-diagnostics/browser-'+viewport.width+'.log',diagnostics.join('\n')+'\nRendered status: '+String(rendered)+'\n'+String(error));
      await page.screenshot({path:'flutter-stage-diagnostics/browser-'+viewport.width+'.png',timeout:5000}).catch(()=>{});
      throw error;
    }finally{await page.close();}
  }
}finally{await browser?.close();await stage.close();}
