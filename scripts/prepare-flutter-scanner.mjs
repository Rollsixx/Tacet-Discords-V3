// Package the standalone scanner directly into Android. The same files
// are served by the isolated QA gateway; no Flutter Web build is required.
import {build} from 'esbuild';
import {cp,mkdir,rm,access,stat,readFile,writeFile} from 'node:fs/promises';
import {createHash} from 'node:crypto';
import {packageAndroidWorker} from './android-ocr-worker.mjs';
import {join} from 'node:path';
import assert from 'node:assert/strict';
import sharp from 'sharp';
import './prepare-ocr.mjs';
const app='flutter_app',native=join(app,'android/app/src/main/assets/tacet-scanner');
await access(join(app,'android/app/src/main/AndroidManifest.xml'));
await mkdir(native,{recursive:true});
for(const name of ['scanner-engine','ocr'])await rm(join(native,name),{recursive:true,force:true});
await mkdir(join(native,'scanner-engine'),{recursive:true});
await build({entryPoints:[join(app,'scanner/scanner.ts')],outfile:join(native,'scanner-engine/scanner.js'),bundle:true,platform:'browser',format:'iife',target:['chrome100'],minify:true,legalComments:'eof'});
for(const name of ['index.html','scanner.css'])await cp(join(app,'scanner',name),join(native,'scanner-engine',name));
await cp('public/ocr',join(native,'ocr'),{recursive:true});
const workerPath=join(native,'ocr','worker.min.js');
const modelPath=join(native,'ocr','lang','eng.traineddata.gz');
const originalWorker=await readFile(workerPath,'utf8');
const model=await readFile(modelPath);
const packaged=packageAndroidWorker(originalWorker,model);
assert.ok(Buffer.byteLength(packaged)<=32*1024*1024,'Packaged worker exceeds Android asset bound');
await writeFile(workerPath,packaged);
// Avoid a second copy in the APK; original website public/ocr is untouched.
await rm(modelPath);
console.log('Android embedded English model SHA-256: '+createHash('sha256').update(model).digest('hex'));
for(const path of ['scanner-engine/index.html','scanner-engine/scanner.js','scanner-engine/scanner.css','ocr/worker.min.js','ocr/core/tesseract-core-lstm.wasm.js']){
  const info=await stat(join(native,path));
  assert.ok(info.isFile()&&info.size>0&&info.size<=32*1024*1024,'Missing or oversized Android OCR asset: '+path);
}
const logo=join(app,'assets/branding/tacet-logo.png');
const mark=await sharp(logo).resize(248,248,{fit:'contain',background:'#090b0f00'}).png().toBuffer();
await sharp({create:{width:432,height:432,channels:4,background:'#090b0f'}}).composite([{input:mark,gravity:'center'}]).png().toFile(join(app,'android/app/src/main/res/drawable-nodpi/tacet_launcher.png'));
console.log('PASS: local Android OCR package and standalone QA scanner prepared (no Flutter Web build)');
