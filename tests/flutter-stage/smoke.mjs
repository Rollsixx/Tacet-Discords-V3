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
import {verifyScanner} from './scanner.mjs';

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
    for(let i=0;i<21;i++){
      const input=fixture(String(887766550+i));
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
  // Hall of Fame fixtures only in the migrated, disposable staging database.
  const hofDb=createClient({url:'file:'+stage.dbPath});
  try{
    const now=new Date().toISOString();
    const exec=(sql,args=[])=>hofDb.execute({sql,args});
    for(const [id,name,icon] of [['qa-a','QA Champion','Hiyuki'],['qa-b','QA Challenger','Aemeath'],['qa-c','QA Third','Chisa']]){
      await exec('INSERT INTO hof_participants(id,display_name,resonator_icon,created_at,updated_at) VALUES(?,?,?,?,?)',[id,name,icon,now,now]);
    }
    for(const [slug,title,status,medals] of [['qa-live','QA Live Tournament','in_progress',0],['qa-final','QA Final Tournament','finalized',1],['qa-private','QA Unpublished Tournament','draft',0]]){
      await exec("INSERT INTO hof_tournaments(slug,title,boss,format,status,capacity_max,roster_published,bracket_published,medals_published,created_at,updated_at,event_date,artwork_data_url) VALUES(?,?,'Crownless','single_elimination',?,8,1,1,?,?,?,?,?)",[slug,title,status,medals,now,now,'2026-01-01','data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jS2sAAAAASUVORK5CYII=']);
      for(const id of ['qa-a','qa-b','qa-c'])await exec("INSERT INTO hof_roster(tournament_slug,participant_id,state,published,updated_at) VALUES(?,?,'confirmed',1,?)",[slug,id,now]);
    }
    for(const [kind,id] of [['gold','qa-a'],['silver','qa-b'],['bronze','qa-c']])await exec("INSERT INTO hof_medals(tournament_slug,medal,participant_id,published) VALUES('qa-final',?,?,1)",[kind,id]);
    await exec("INSERT INTO hof_matches(id,tournament_slug,round_number,round_label,match_order,participant_a,participant_b,state,phase_state,match_boss,updated_at) VALUES('qa-match','qa-live',1,'Semifinal',1,'qa-a','qa-b','in_progress','live','Crownless',?)",[now]);
    await exec("INSERT INTO hof_matches(id,tournament_slug,round_number,round_label,match_order,participant_a,participant_b,state,phase_state,winner_id,outcome,outcome_published,updated_at) VALUES('qa-hidden','qa-live',2,'Final',1,'qa-a','qa-c','pending_publication','complete','qa-a','secret outcome',0,?)",[now]);
    await exec("INSERT INTO hof_match_dependencies(match_id,depends_on_match_id,dependency_type,target_slot) VALUES('qa-hidden','qa-match','winner','a')");
    for(const [step,slot,action,resonator] of [[1,'a','pick','Hiyuki'],[2,'b','ban','Chisa']])await exec("INSERT INTO hof_draft_steps(match_id,step_number,actor_slot,action,resonator,created_by,created_at) VALUES('qa-match',?,?,?,?,?,?)",[step,slot,action,resonator,'qa',now]);
    await exec("INSERT INTO hof_announcements(id,tournament_slug,category,title,body,published,updated_at) VALUES('qa-note','qa-live','general','QA announcement','Published test notice',1,?)",[now]);
    await exec("INSERT INTO app_settings(key,value,updated_at) VALUES('feature:hof-public-match-view','true',?) ON CONFLICT(key) DO UPDATE SET value=excluded.value,updated_at=excluded.updated_at",[now]);
  }finally{hofDb.close();}
  const hofGet=async path=>{const r=await api(path);assert.equal(r.status,200,path);assert.equal(r.headers.get('x-tacet-environment'),'isolated-local');return r.json();};
  const hof=await hofGet('/api/hall-of-fame?section=hologram');
  assert.equal(hof.current.slug,'qa-live');assert.equal(hof.medalists.length,1);assert.equal(hof.medalists[0].medals.length,3);assert.equal(hof.participants.total,3);
  const event=(await hofGet('/api/hall-of-fame?section=event&slug=qa-live&includeBracket=1')).event;
  assert.equal(event.matches.length,2);assert.equal(event.matches[0].draftSteps.length,2);assert.equal(event.matches[1].winner,null);assert.equal(event.matches[1].outcome,'');assert.equal(event.matches[1].dependencies[0].dependsOnMatchId,'qa-match');
  assert.equal((await hofGet('/api/hall-of-fame?section=event&slug=qa-private')).event,null);
  assert.equal((await hofGet('/api/hall-of-fame?section=event&slug=qa-live&tab=participants')).event.roster.length,3);
  assert.equal((await hofGet('/api/hall-of-fame?section=event&slug=qa-live&tab=announcements')).event.announcements.length,1);
  assert.equal((await hofGet('/api/hall-of-fame?section=archive&year=2026&boss=Crownless')).items.length,1);
  assert.equal((await hofGet('/api/hall-of-fame?section=participant&id=qa-a')).participant.history.length,2);
  const broadcast=await hofGet('/api/hall-of-fame/overlay?slug=qa-live');
  assert.equal(broadcast.scene,'match');assert.equal(broadcast.draft.length,2);assert.equal(broadcast.matches[1].winnerId,null);
  assert.equal((await api('/api/hall-of-fame/overlay?slug=qa-private')).status,404);
  assert.equal((await api('/api/hall-of-fame/artwork/qa-live')).status,200);
  assert.equal((await api('/api/hall-of-fame/artwork/qa-private')).status,404);
  assert.equal((await api('/api/hall-of-fame/admin')).status,403);
  console.log('PASS: published tournament, medals, participant history, bracket dependencies, hidden result, draft and overlay contracts');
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
  const board=await api('/api/public/leaderboards?character=Hiyuki&page=1');
  assert.equal(board.status,200);
  const boardData=await board.json();
  assert.equal(boardData.totalBuilds,21);
  assert.equal(boardData.hasMore,true);
  assert.ok(boardData.medalEligibility.includes('Hiyuki'));
  assert.equal(typeof boardData.rotationReady,'boolean');
  assert.deepEqual(boardData.builds.map(b=>b.rank),Array.from({length:20},(_,i)=>i+1));
  assert.equal(boardData.builds[0].score,1000);
  assert.equal(boardData.builds[0].id,rankedId);
  const second=await api('/api/public/leaderboards?character=Hiyuki&page=2');
  assert.equal(second.status,200);
  const secondData=await second.json();
  assert.equal(secondData.page,2);
  assert.equal(secondData.hasMore,false);
  assert.equal(secondData.totalBuilds,21);
  assert.deepEqual(secondData.builds.map(b=>b.rank),[21]);
  for(const search of ['887766570','Home Player 20']){
    const filtered=await api('/api/public/leaderboards?character=Hiyuki&search='+encodeURIComponent(search));
    assert.equal(filtered.status,200);
    const data=await filtered.json();
    assert.equal(data.totalBuilds,1);
    assert.equal(data.builds[0].rank,21);
    assert.equal(data.builds[0].uid,'887766570');
  }
  console.log('PASS: authoritative leaderboard ordering, global rank after search, medal eligibility and 20-row pagination');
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
    {viewport:{width:768,height:1024},locale:'en-US',path:'/hall-of-fame?tab=hologram'},
    {viewport:{width:390,height:844},locale:'en-PH',path:'/hall-of-fame?tab=hologram&view=event&slug=qa-live&detail=matches'},
    {viewport:{width:390,height:844},locale:'en-PH',path:'/'},
    {viewport:{width:1440,height:900},locale:'en-US',path:'/profiles?uid=887766550&build='+rankedId},
    {viewport:{width:390,height:844},locale:'en-PH',path:'/profiles?build='+fixtureId},
    {viewport:{width:1440,height:900},locale:'en-US',path:'/leaderboards?character=Hiyuki'},
    {viewport:{width:390,height:844},locale:'en-PH',path:'/leaderboards?character=Hiyuki&page=2'},
    {viewport:{width:390,height:844},locale:'en-PH',path:'/leaderboards?character=Hiyuki&search=Home%20Player%2020'},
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
      if(path.startsWith('/leaderboards?')){
        const query=new URL(path,stage.origin).searchParams;
        const expectedPage=query.get('page')||'1';
        const expectedSearch=query.get('search')||'';
        const filtered=expectedPage==='2'||expectedSearch!=='';
        const expectedFrame='TACET_LEADERBOARD_FRAME:Hiyuki:'+expectedPage+':'+(filtered?'1:21':'20:1')+':'+(viewport.width>=1024?'desktop':'mobile');
        featureChecks.push(page.waitForEvent('console',{predicate:m=>m.text().startsWith('TACET_LEADERBOARD_FRAME:'),timeout:90000}).then(m=>assert.equal(m.text(),expectedFrame)));
        featureChecks.push(page.waitForResponse(r=>{
          const url=new URL(r.url());
          return url.origin===stage.origin&&url.pathname==='/api/public/leaderboards'&&url.searchParams.get('character')==='Hiyuki'&&url.searchParams.get('page')===expectedPage&&url.searchParams.get('search')===expectedSearch;
        },{timeout:90000}).then(r=>{
          assert.equal(r.status(),200);assert.equal(r.headers()['x-tacet-environment'],'isolated-local');
        }));
      }
      if(path.startsWith('/hall-of-fame?')){
        const expected=path.includes('view=event')?'TACET_HOF_FRAME:event:2:0':'TACET_HOF_FRAME:hologram:1:3';
        featureChecks.push(page.waitForEvent('console',{predicate:m=>m.text().startsWith('TACET_HOF_FRAME:'),timeout:90000}).then(m=>assert.equal(m.text(),expected)));
        featureChecks.push(page.waitForResponse(r=>new URL(r.url()).origin===stage.origin&&new URL(r.url()).pathname==='/api/hall-of-fame',{timeout:90000}).then(r=>assert.equal(r.status(),200)));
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
      await page.screenshot({path:'flutter-stage-screenshots/'+(path.startsWith('/hall-of-fame?')?'hof-':path==='/'?'home-':path.includes('build=')?'profile-detail-':path.startsWith('/leaderboards?')?(path.includes('search=')?'leaderboard-search-':'leaderboard-'):'shell-')+viewport.width+'.png',timeout:15000});
      console.log('PASS: compiled Flutter Web health request at '+viewport.width+'px / '+locale+' / '+path+' (local resources only)');
    }catch(error){
      await mkdir('flutter-stage-diagnostics',{recursive:true});
      await writeFile('flutter-stage-diagnostics/browser-'+viewport.width+'.log',diagnostics.join('\n')+'\n'+String(error));
      await page.screenshot({path:'flutter-stage-diagnostics/browser-'+viewport.width+'.png',timeout:5000}).catch(()=>{});
      throw error;
    }finally{await page.close();}
  }
  // Standalone overlay intentionally has no application shell health probe.
  for(const layout of ['landscape','vertical']){
    const page=await browser.newPage({viewport:layout==='landscape'?{width:1440,height:900}:{width:390,height:844},locale:'en-US',serviceWorkers:'block'});
    try{
      await page.route('**/*',route=>new URL(route.request().url()).origin===stage.origin||['data:','blob:','about:'].includes(new URL(route.request().url()).protocol)?route.continue():route.abort());
      const frame=page.waitForEvent('console',{predicate:m=>m.text().startsWith('TACET_HOF_OVERLAY_FRAME:'),timeout:90000});
      const response=page.waitForResponse(r=>new URL(r.url()).pathname==='/api/hall-of-fame/overlay',{timeout:90000});
      const [,message,result]=await Promise.all([page.goto(stage.origin+'/hall-of-fame/overlay?slug=qa-live&layout='+layout),frame,response]);
      assert.equal(message.text(),'TACET_HOF_OVERLAY_FRAME:match:2:2');
      assert.equal(result.status(),200);assert.equal(result.headers()['x-tacet-environment'],'isolated-local');
      await page.screenshot({path:'flutter-stage-screenshots/hof-overlay-'+layout+'.png'});
      console.log('PASS: Hall of Fame standalone '+layout+' overlay');
    }finally{await page.close();}
  }
  await verifyScanner(browser,stage);
}finally{await browser?.close();await stage.close();}
