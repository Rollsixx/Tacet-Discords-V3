import assert from 'node:assert/strict';
import {test} from 'node:test';
import {createClient} from '@libsql/client';
import {migrate} from './database.ts';
import {initializeRotations} from './rotations/store.mjs';
import {refreshLeaderboardRankHistory} from './queries.ts';

function traceDatabase(client,counts){
 return new Proxy(client,{get(target,property){
  const value=Reflect.get(target,property,target);
  if(property==='execute')return async(...args)=>{
   const input=args[0],sql=typeof input==='string'?input:input?.sql||'';
   if(/^SELECT character FROM rotation_active\b/i.test(sql))counts.initializeReads++;
   if(/^SELECT v\.policy_id FROM rotation_active\b/i.test(sql))counts.perCharacterPolicyReads++;
   if(/^SELECT a\.character,v\.policy_id FROM rotation_active\b/i.test(sql))counts.batchPolicyReads++;
   if(/^WITH candidates AS \(/i.test(sql)&&sql.includes('rotation_active'))counts.rankedBoardReads++;
   return Reflect.apply(value,target,args);
  };
  if(property==='transaction')return async(...args)=>traceDatabase(await Reflect.apply(value,target,args),counts);
  return typeof value==='function'?value.bind(target):value;
 }});
}

test('rotation maintenance reads the active roster once and refreshes only dirty rank boards',async()=>{
 const db=createClient({url:'file::memory:'});
 try{
  await migrate(db);
  await initializeRotations(db);
  const counts={initializeReads:0,perCharacterPolicyReads:0,batchPolicyReads:0,rankedBoardReads:0};
  const traced=traceDatabase(db,counts);
  await initializeRotations(traced);
  assert.equal(counts.initializeReads,1,'rotation initialization should read the active roster once');
  // Current rank-history implementation uses dirty clocks and resolves the
  // active policy inside the ranked-board SQL, not a separate roster read.
  await refreshLeaderboardRankHistory(traced);
  counts.rankedBoardReads=0;
  counts.batchPolicyReads=0;
  counts.perCharacterPolicyReads=0;
  await db.execute({sql:"INSERT INTO leaderboard_rank_clock(character,revision,dirty) VALUES('Carlotta',1,1) ON CONFLICT(character) DO UPDATE SET revision=revision+1,dirty=1"});
  const dirty=await refreshLeaderboardRankHistory(traced,{characters:['Carlotta']});
  assert.equal(dirty.refreshed,1);
  assert.equal(counts.rankedBoardReads,1,'one dirty board should read its ranked rows once');
  const clean=await refreshLeaderboardRankHistory(traced,{characters:['Carlotta']});
  assert.equal(clean.refreshed,0);
  assert.equal(counts.rankedBoardReads,1,'clean board should reuse its persisted snapshot');
  assert.equal(counts.batchPolicyReads,0,'rank policy is resolved in the board query');
  assert.equal(counts.perCharacterPolicyReads,0,'rank history should not issue standalone per-Resonator policy queries');
 }finally{db.close();}
});
