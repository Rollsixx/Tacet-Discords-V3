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
import {moderate,scoringReadiness} from '../../src/lib/server/store.ts';
import {eligibleMedalCharacters} from '../../src/lib/server/medal-eligibility.ts';
import {HOME_FEATURED_ROTATION_MS} from '../../src/lib/server/home-featured.mjs';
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
  // Restore the original eligibility before creating deterministic Home fixtures.
  assert.equal((await api('/api/admin/medal-eligibility',{method:'POST',headers:{...auth,Origin:stage.origin},body:JSON.stringify({character:character.name,eligible:character.eligible})})).status,200);
  console.log('PASS: real isolated APIs, public reads, authentication, invalid scanner/submission rejection, cross-origin protection, authorized isolated database mutation');
  // Seed a synthetic approved but unranked record using the real store.
  // This DB belongs to the temporary staging process; no production connection.
  const fixtureDb=createClient({url:'file:'+stage.dbPath});
  let fixtureId,rankedId;
  try {
    const result=await submit(validateSubmission(fixture()),fixtureDb);
    fixtureId=result.id;
    await moderate(fixtureId,'approved','CI test moderator','Explicit unranked synthetic API fixture',true,fixtureDb,true);
    // Mirror the existing Home regression fixture: synthetic scores exercise
    // the real ranking read path, not the damage engine or OCR accuracy.
    for(let i=0;i<6;i++){
      const input=fixture('88776655'+i);
      input.character='Hiyuki';input.ign='Home Player '+i;
      const saved=await submit(validateSubmission(input),fixtureDb);
      await moderate(saved.id,'approved','QA','Explicit unranked synthetic Home fixture',true,fixtureDb,true);
      if(i===0)rankedId=saved.id;
      await fixtureDb.execute({sql:'INSERT INTO calculation_results(submission_id,score,engine_version,data_version,reference_case_version,verified_at,policy_id,details) VALUES (?,?,?,?,?,?,?,?)',args:[saved.id,1000-i,scoringReadiness.engineVersion,scoringReadiness.dataVersion,'test',new Date().toISOString(),scoringReadiness.policyId,JSON.stringify(i===0?{weapon:'AzureOath',displayStats:{totalHp:18000,totalAtk:2200,totalDef:1100,totalCritRate:0.7,totalCritDMG:2.6,energyRegen:1.2},identities:Array.from({length:5},()=>({echo:'TestEcho',set:'TestSonata'}))}:{})]});
    }
    const selected=['Hiyuki','Aemeath','Chisa'];
    const pool=await eligibleMedalCharacters(fixtureDb);
    assert.ok(selected.every(name=>pool.includes(name)));
    const now=Date.now();
    const rotation={version:1,cycle:1,pool,played:selected,remaining:pool.filter(name=>!selected.includes(name)),featured:selected,startedAt:now,nextShuffleAt:now+HOME_FEATURED_ROTATION_MS};
    await fixtureDb.execute({sql:"INSERT INTO app_settings(key,value,updated_at) VALUES('home_featured_rotation_v1',?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value,updated_at=excluded.updated_at",args:[JSON.stringify(rotation),new Date(now).toISOString()]});
  } finally { fixtureDb.close(); }
  const approvedStatus=await api('/api/public/submission-status/'+fixtureId);
  assert.equal(approvedStatus.status,200,'Approved unranked submission status must be available');
  assert.deepEqual(await approvedStatus.json(),{status:'approved',rankReady:false});
  const unknownStatus=await api('/api/public/submission-status/00000000-0000-4000-8000-000000000000');
  assert.equal(unknownStatus.status,404);
  console.log('PASS: submission status HTTP contract for approved unranked and unknown IDs');
  assert.ok(rankedId);
  const rankedProfile=await api('/api/public/players?uid=887766550');
  assert.equal(rankedProfile.status,200);
  const rankedPayload=await rankedProfile.json();
  assert.equal(rankedPayload.builds[0].id,rankedId);
  assert.equal(rankedPayload.builds[0].data.assessment.calculation.displayStats.totalAtk,2200);
  assert.equal(rankedPayload.builds[0].data.assessment.calculation.identities.length,5);
  assert.equal(rankedPayload.medals.top1,1);
  const patchProfile=await api('/api/public/players?uid=887766550&patch=1');
  assert.equal(patchProfile.status,200);assert.equal((await patchProfile.json()).builds.length,0);
  const image=await api('/api/assets/'+rankedId+'-1-portrait');
  assert.equal(image.status,200);assert.equal(image.headers.get('content-type'),'image/png');
  assert.equal(Buffer.from(await image.arrayBuffer()).subarray(0,8).toString('hex'),'89504e470d0a1a0a');
  console.log('PASS: actual profile payload, calculation details, patch filtering and approved crop');
  const live=spawn('flutter',['test','--reporter','expanded','test/live_api_contract_test.dart'],{
    cwd:'flutter_app',stdio:'inherit',env:{...process.env,
      TACET_LIVE_TEST_ORIGIN:stage.origin,TACET_LIVE_TEST_TOKEN:stage.token,TACET_LIVE_TEST_BUILD:fixtureId,TACET_LIVE_RANKED_BUILD:rankedId},
  });
  const [code]=await once(live,'exit');
  assert.equal(code,0,'Dart live API contract tests failed');
  console.log('PASS: Dart typed repositories against real isolated API, synthetic record, unranked score, staff authentication and pagination');
  const homeContract=await api('/api/public/home');
  assert.equal(homeContract.status,200);
  const homeData=await homeContract.json();
  assert.deepEqual(homeData.featured.map(r=>r.name),['Hiyuki','Aemeath','Chisa']);
  assert.deepEqual(homeData.boards[0].players.map(p=>p.rank),[1,2,3,4,5]);
  assert.equal(homeData.topPlayers.length,3);
  assert.deepEqual(homeData.topPlayers.map(p=>p.points),[3,2,1]);
  const searchContract=await api('/api/public/players?search=Test%20Rover');
  assert.equal(searchContract.status,200);
  const searchData=await searchContract.json();
  assert.equal(searchData.players.length,1);
  assert.equal(searchData.players[0].uid,'812345678');
  console.log('PASS: actual Home ranking, medal and player-search payloads with synthetic fixtures');
  browser=await chromium.launch({headless:true});
  for(const {viewport,locale,path} of [
    {viewport:{width:1440,height:900},locale:'en-US',path:'/'},
    {viewport:{width:390,height:844},locale:'en-PH',path:'/profiles?search=Test%20Rover'},
    {viewport:{width:768,height:1024},locale:'en-US',path:'/hall-of-fame'},
    {viewport:{width:390,height:844},locale:'en-PH',path:'/'},
    {viewport:{width:1440,height:900},locale:'en-US',path:'/profiles?uid=887766550&build='+rankedId},
    {viewport:{width:390,height:844},locale:'en-PH',path:'/profiles?build='+fixtureId},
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
      // Register the app's post-frame terminal-state observer before navigation.
      // Both real HTTP requests and the app's decoded/rendered state must pass.
      const framePromise=page.waitForEvent('console',{
        predicate:message=>message.text().startsWith('TACET_STAGING_FRAME:'),
        timeout:90000,
      });
      const frameCheck=framePromise.then(message=>{
        assert.equal(message.text(),'TACET_STAGING_FRAME:ready','Flutter rendered a failed staging state');
        return message;
      });
      const featureChecks=[];
      if(path==='/'){
        featureChecks.push(page.waitForEvent('console',{predicate:m=>m.text().startsWith('TACET_HOME_FRAME:'),timeout:90000}).then(m=>{
          assert.equal(m.text(),'TACET_HOME_FRAME:3:5:3');
        }));
      }
      if(path.startsWith('/profiles?search=')){
        featureChecks.push(page.waitForEvent('console',{predicate:m=>m.text().startsWith('TACET_PLAYER_SEARCH_FRAME:'),timeout:90000}).then(m=>{
          assert.equal(m.text(),'TACET_PLAYER_SEARCH_FRAME:1');
        }));
        featureChecks.push(page.waitForResponse(r=>new URL(r.url()).origin===stage.origin&&new URL(r.url()).pathname==='/api/public/players'&&new URL(r.url()).searchParams.get('search')==='Test Rover',{timeout:90000}).then(r=>{
          assert.equal(r.status(),200);assert.equal(r.headers()['x-tacet-environment'],'isolated-local');
        }));
      }
      if(path.includes('build=')){
        featureChecks.push(page.waitForEvent('console',{predicate:m=>m.text().startsWith('TACET_PROFILE_FRAME:'),timeout:90000}).then(m=>{
          assert.equal(m.text(),'TACET_PROFILE_FRAME:1:5');
        }));
        featureChecks.push(page.waitForResponse(r=>new URL(r.url()).origin===stage.origin&&new URL(r.url()).pathname==='/api/public/builds',{timeout:90000}).then(r=>assert.equal(r.status(),200)));
        featureChecks.push(page.waitForResponse(r=>new URL(r.url()).origin===stage.origin&&new URL(r.url()).pathname==='/api/public/players'&&new URL(r.url()).searchParams.has('uid'),{timeout:90000}).then(r=>assert.equal(r.status(),200)));
        featureChecks.push(page.waitForResponse(r=>new URL(r.url()).origin===stage.origin&&new URL(r.url()).pathname.endsWith('-1-portrait'),{timeout:90000}).then(r=>assert.equal(r.status(),200)));
      }
      const [,response,homeResponse]=await Promise.race([Promise.all([
        page.goto(stage.origin+path,{waitUntil:'domcontentloaded'}),responsePromise,homePromise,frameCheck,...featureChecks,
      ]),startupError]);
      assert.equal(homeResponse.status(),200);
      assert.equal(homeResponse.headers()['x-tacet-environment'],'isolated-local');
      assert.equal(response.status(),200);
      assert.equal(response.headers()['x-tacet-environment'],'isolated-local');
      record('application state','Staging database ready (typed health and Home decoded; widget frame completed)');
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
      await page.screenshot({path:'flutter-stage-screenshots/'+(path==='/'?'home-':path.includes('build=')?'profile-detail-':'shell-')+viewport.width+'.png',timeout:15000});
      console.log('PASS: compiled Flutter Web health request at '+viewport.width+'px / '+locale+' / '+path+' (local resources only)');
    }catch(error){
      await mkdir('flutter-stage-diagnostics',{recursive:true});
      await writeFile('flutter-stage-diagnostics/browser-'+viewport.width+'.log',diagnostics.join('\n')+'\n'+String(error));
      await page.screenshot({path:'flutter-stage-diagnostics/browser-'+viewport.width+'.png',timeout:5000}).catch(()=>{});
      throw error;
    }finally{await page.close();}
  }
}finally{await browser?.close();await stage.close();}
