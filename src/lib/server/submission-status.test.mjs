import test from "node:test";
import assert from "node:assert/strict";
import {readPublicSubmissionState,readRejectionReason,publicRankReadiness,PUBLIC_SUBMISSION_STATUS_SQL} from "./submission-status.mjs";

test("public status lookup only exposes pending or approved submissions",()=>{
  assert.equal(readPublicSubmissionState("pending"),"pending");
  assert.equal(readPublicSubmissionState("approved"),"approved");
  assert.equal(readPublicSubmissionState("deleted"),null);
  assert.equal(readPublicSubmissionState("moderator-only"),null);
});

test("approved submission status distinguishes rank-ready and unranked builds",()=>{
  assert.equal(publicRankReadiness("approved",123),true);
  assert.equal(publicRankReadiness("approved",null),false);
  assert.equal(publicRankReadiness("pending",123),false);
});

test("rejection status contains the reviewer message without the internal reason code",()=>{
  assert.equal(readRejectionReason("MISMATCH: Echo stats did not match the screenshot."),"Echo stats did not match the screenshot.");
  assert.equal(readRejectionReason(""),"Submission did not meet review requirements.");
});

import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createClient} from '@libsql/client';
import {migrate} from './database.ts';
import {fixture} from './fixtures.mjs';
import {validateSubmission} from './validation.ts';
import {submit} from './submission-store.ts';
import {moderate} from './store.ts';
import {ENGINE_VERSION,DATA_VERSION,POLICY_VERSION} from './scoring-versions.mjs';

test('public status SQL runs on migrated schema and preserves scoring gates',async()=>{
  const dir=await mkdtemp(join(tmpdir(),'tacet-status-sql-'));
  const db=createClient({url:'file:'+join(dir,'status.db')});
  try{
    await migrate(db);
    const columns=(await db.execute('PRAGMA table_info(calculation_results)')).rows;
    assert.equal(columns.find(c=>c.name==='submission_id')?.pk,1);
    assert.ok(columns.some(c=>c.name==='verified_at'));
    assert.ok(!columns.some(c=>c.name==='created_at'));
    const {id}=await submit(validateSubmission(fixture()),db);
    const lookup=async(key=id)=>(await db.execute({sql:PUBLIC_SUBMISSION_STATUS_SQL,args:[ENGINE_VERSION,DATA_VERSION,POLICY_VERSION,key]})).rows[0];
    const pending=await lookup();
    assert.equal(pending.status,'pending');
    assert.equal(pending.rank_score,null);
    await moderate(id,'approved','Test moderator','Explicit unranked synthetic status fixture',true,db,true);
    const approved=await lookup();
    assert.equal(approved.status,'approved');
    assert.equal(approved.rank_score,null);
    assert.equal(await lookup('00000000-0000-4000-8000-000000000000'),undefined);
    // Inject a synthetic calculation strictly inside this test DB to exercise
    // the existing read-side gates; this is not a scoring-engine accuracy test.
    const active=(await db.execute({sql:'SELECT v.policy_id FROM rotation_active a JOIN rotation_versions v ON v.id=a.version_id WHERE a.character=?',args:['Jinhsi']})).rows[0];
    const policy=active?.policy_id??POLICY_VERSION;
    await db.execute({sql:`INSERT INTO calculation_results(submission_id,score,engine_version,data_version,reference_case_version,verified_at,policy_id,details) VALUES(?,?,?,?,?,?,?,?) ON CONFLICT(submission_id) DO UPDATE SET score=excluded.score,engine_version=excluded.engine_version,data_version=excluded.data_version,policy_id=excluded.policy_id`,args:[id,123,ENGINE_VERSION,DATA_VERSION,'synthetic-test',new Date().toISOString(),policy,'{}']});
    assert.equal((await lookup()).rank_score,123);
    await db.execute({sql:'UPDATE calculation_results SET policy_id=? WHERE submission_id=?',args:['synthetic-stale-policy',id]});
    assert.equal((await lookup()).rank_score,null);
    await db.execute({sql:'UPDATE calculation_results SET policy_id=? WHERE submission_id=?',args:[policy,id]});
    await db.execute({sql:'UPDATE submissions SET identity_verified=0 WHERE id=?',args:[id]});
    assert.equal((await lookup()).rank_score,null);
  }finally{
    db.close();
    await rm(dir,{recursive:true,force:true,maxRetries:10,retryDelay:200});
  }
});
