import assert from 'node:assert/strict';
import {test} from 'node:test';
import {isValidHomeFeatured,resolveHomeRotation,HOME_FEATURED_ROTATION_MS} from './home-featured.mjs';

const supported=['Hiyuki','Carlotta','Lynae','Chisa'];
const now=Date.UTC(2026,0,1);
const random=()=>0.5;

test('accepts exactly three distinct supported Home Resonators',()=>{
 assert.equal(isValidHomeFeatured(['Lynae','Carlotta','Hiyuki'],supported),true);
});
test('rejects duplicates, missing names, unsupported names, and wrong counts',()=>{
 for(const value of [['Hiyuki','Hiyuki','Chisa'],['Hiyuki','Chisa'],['Hiyuki','Chisa','Future'],[],null])assert.equal(isValidHomeFeatured(value,supported),false);
});
test('invalid persisted rotation resets to a valid supported selection',()=>{
 const result=resolveHomeRotation({version:1,featured:['Hiyuki','Hiyuki','Future']},supported,now,random);
 assert.equal(result.changed,true);
 assert.equal(isValidHomeFeatured(result.state.featured,supported),true);
 assert.equal(result.state.nextShuffleAt,now+HOME_FEATURED_ROTATION_MS);
});
test('persisted rotation stays stable until due and exhausts the pool without repeats',()=>{
 const first=resolveHomeRotation(null,supported,now,random).state;
 const stable=resolveHomeRotation(first,supported,now+1,()=>0);
 assert.equal(stable.changed,false);
 assert.deepEqual(stable.state,first);
 const second=resolveHomeRotation(first,supported,now+HOME_FEATURED_ROTATION_MS,random).state;
 assert.equal(second.cycle,1);
 assert.equal(second.featured.length,1);
 assert.equal(new Set([...first.featured,...second.featured]).size,supported.length);
 assert.deepEqual(new Set(second.played),new Set(supported));
 const third=resolveHomeRotation(second,supported,now+2*HOME_FEATURED_ROTATION_MS,random).state;
 assert.equal(third.cycle,2);
 assert.equal(third.featured.length,3);
});
