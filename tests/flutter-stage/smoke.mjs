import assert from 'node:assert/strict';
import {mkdtemp,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {chromium} from '@playwright/test';
import {createClient} from '@libsql/client';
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
  browser=await chromium.launch({headless:true});
  for(const viewport of [{width:1440,height:900},{width:390,height:844}]){
    const page=await browser.newPage({viewport});
    try{
      const responsePromise=page.waitForResponse(r=>r.url()===stage.origin+'/api/health',{timeout:90000});
      await page.goto(stage.origin,{waitUntil:'domcontentloaded'});
      const response=await responsePromise;
      assert.equal(response.status(),200);
      assert.equal(response.headers()['x-tacet-environment'],'isolated-local');
      assert.equal((await response.json()).database,'ready');
      console.log('PASS: compiled Flutter Web health request at '+viewport.width+'px');
    }finally{await page.close();}
  }
}finally{await browser?.close();await stage.close();}
