import test from 'node:test';
import assert from 'node:assert/strict';
import {runInNewContext} from 'node:vm';
import {gzipSync} from 'node:zlib';
import {packageAndroidWorker} from '../../scripts/android-ocr-worker.mjs';

test('Android worker serves exact embedded gzip model without a separate network fetch',async()=>{
  const model=gzipSync(Buffer.from('synthetic transport test only'));
  const worker='self.originalWorkerLoaded=true;';
  const source=packageAndroidWorker(worker,model);
  assert.ok(source.endsWith(worker));
  const calls=[];
  const self={location:{href:'http://127.0.0.1:54321/ocr/worker.min.js'},fetch:async(...args)=>{calls.push(args);return new Response('delegated');}};
  runInNewContext(source,{self,URL,Response,atob,Uint8Array});
  assert.equal(self.originalWorkerLoaded,true);
  for(const input of ['/ocr/lang/eng.traineddata.gz',new URL('http://127.0.0.1:54321/ocr/lang/eng.traineddata.gz'),new Request('http://127.0.0.1:54321/ocr/lang/eng.traineddata.gz')]){
    const response=await self.fetch(input);
    assert.equal(response.status,200);
    assert.deepEqual(Buffer.from(await response.arrayBuffer()),model);
  }
  assert.equal(calls.length,0);
  for(const input of ['/ocr/core/tesseract-core-lstm.wasm.js','http://127.0.0.1:54322/ocr/lang/eng.traineddata.gz','/ocr/lang/eng.traineddata.gz?other=1']){
    assert.equal(await (await self.fetch(input)).text(),'delegated');
  }
  assert.equal(await (await self.fetch('/ocr/lang/eng.traineddata.gz',{method:'POST'})).text(),'delegated');
  assert.equal(calls.length,4);
});

test('missing embedded model fails explicitly instead of making a network request',async()=>{
  const model=gzipSync(Buffer.from('synthetic transport test only'));
  const source=packageAndroidWorker('self.originalWorkerLoaded=true;',model).replace("const encoded = '"+model.toString('base64')+"';","const encoded = '';");
  const self={location:{href:'http://127.0.0.1:54321/ocr/worker.min.js'},fetch:async()=>{throw Error('Unexpected network fetch');}};
  runInNewContext(source,{self,URL,Response,atob,Uint8Array});
  await assert.rejects(self.fetch('/ocr/lang/eng.traineddata.gz'),/Packaged English OCR language data is missing/);
  assert.throws(()=>packageAndroidWorker('worker',Buffer.from('bad data')),/gzip/);
});
