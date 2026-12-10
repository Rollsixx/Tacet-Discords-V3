// Generate identical browser and native scanner assets from the unchanged source.
import {build} from 'esbuild';
import {cp,mkdir,rm,access} from 'node:fs/promises';
import {join} from 'node:path';
import sharp from 'sharp';
import './prepare-ocr.mjs';
const app='flutter_app',web=join(app,'build/web'),native=join(app,'android/app/src/main/assets/tacet-scanner');
await access(join(web,'index.html'));
await mkdir(join(web,'icons'),{recursive:true});
await mkdir(join(web,'scanner-engine'),{recursive:true});
await build({entryPoints:[join(app,'scanner/scanner.ts')],outfile:join(web,'scanner-engine/scanner.js'),bundle:true,platform:'browser',format:'iife',target:['chrome100'],minify:true,legalComments:'eof'});
for(const name of ['index.html','scanner.css'])await cp(join(app,'scanner',name),join(web,'scanner-engine',name));
await rm(join(web,'ocr'),{recursive:true,force:true});
await cp('public/ocr',join(web,'ocr'),{recursive:true});
await mkdir(native,{recursive:true});
for(const name of ['scanner-engine','ocr']){
  await rm(join(native,name),{recursive:true,force:true});
  await cp(join(web,name),join(native,name),{recursive:true});
}
// Pad the original transparent mark into the Android 12 icon safe area.
const logo=join(app,'assets/branding/tacet-logo.png');
const mark=await sharp(logo).resize(248,248,{fit:'contain',background:'#090b0f00'}).png().toBuffer();
await sharp({create:{width:432,height:432,channels:4,background:'#090b0f'}}).composite([{input:mark,gravity:'center'}]).png().toFile(join(app,'android/app/src/main/res/drawable-nodpi/tacet_launcher.png'));
for(const size of [192,512]){
  await sharp(logo).resize(size,size,{fit:'contain',background:'#090b0f'}).png().toFile(join(web,'icons','Icon-'+size+'.png'));
  const inner=Math.round(size*.58);
  const icon=await sharp(logo).resize(inner,inner,{fit:'contain',background:'#090b0f00'}).png().toBuffer();
  await sharp({create:{width:size,height:size,channels:4,background:'#090b0f'}}).composite([{input:icon,gravity:'center'}]).png().toFile(join(web,'icons','Icon-maskable-'+size+'.png'));
}
await sharp(logo).resize(32,32,{fit:'contain',background:'#090b0f'}).png().toFile(join(web,'favicon.png'));
console.log('PASS: identical local OCR assets packaged for Flutter Web and Android');
