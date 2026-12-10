import assert from 'node:assert/strict';
import sharp from 'sharp';
import {mkdir,writeFile,readFile} from 'node:fs/promises';
import {parseSubstat} from '../../src/lib/scanner/stat-validation.ts';

const xml=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;');
const label=(x,y,size,value,fill='#ffffff')=>'<text x="'+x+'" y="'+y+'" font-family="DejaVu Sans" font-size="'+size+'" fill="'+fill+'">'+xml(value)+'</text>';
const costs=['4','3','1','1','1'];
const stats=['ATK 40','DEF 60','HP 320','Crit. Rate 6.3%','Crit. DMG 15%'];
export async function card(slots){
  const header=label(70,63,39,'Hiyuki LV.90')+label(17,106,19,'Player ID: QA Player','#e9d2a1')+label(17,131,17,'UID:','#e9d2a1')+label(58,129,17,'833333333','#e9d2a1');
  const fields=Array.from({length:slots},(_,i)=>{
    const x=i*374;
    return label(338+x,693,20,costs[i])+label(218+x,742,20,'ATK')+[902,940,972,1006,1041].map((y,j)=>label(68+x,y,20,stats[j])).join('');
  }).join('');
  return sharp(Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080"><rect width="1920" height="1080" fill="#191021"/>'+header+fields+'</svg>')).png().toBuffer();
}
// Exercise the original >1 MB compression path without changing OCR regions.
export async function largeCard(){
  const width=1920,height=420;
  const noise=Buffer.alloc(width*height*3);
  let seed=123456789;
  for(let i=0;i<noise.length;i++){
    seed^=seed<<13;seed^=seed>>>17;seed^=seed<<5;
    noise[i]=seed&255;
  }
  const overlay=await sharp(noise,{raw:{width,height,channels:3}}).png().toBuffer();
  const result=await sharp(await card(5)).composite([{input:overlay,left:0,top:200}]).png().toBuffer();
  assert.ok(result.length>1000000&&result.length<10*1024*1024);
  return result;
}
export async function verifyScanner(browser,stage){
  const page=await browser.newPage({viewport:{width:390,height:844},locale:'en-US',serviceWorkers:'block'});
  const external=[],errors=[],ocr=[];
  page.on('pageerror',e=>errors.push(e.message));
  page.on('response',r=>{if(r.url().includes('/ocr/'))ocr.push([r.url(),r.status()]);});
  await page.route('**/*',route=>{
    const url=new URL(route.request().url());
    if(url.origin===stage.origin||['data:','blob:','about:'].includes(url.protocol))return route.continue();
    external.push(url.origin);return route.abort();
  });
  try{
    const navigation=await page.goto(stage.origin+'/scanner-engine/index.html',{waitUntil:'domcontentloaded'});
    assert.equal(navigation.status(),200);
    const frame=page;
    await frame.locator('#file').waitFor({state:'visible',timeout:90000});
    assert.equal(await frame.locator('#file').getAttribute('accept'),'image/png,image/jpeg,image/webp');
    const setFile=buffer=>frame.locator('#file').setInputFiles({name:'synthetic-qa.png',mimeType:'image/png',buffer});
    const wrong=await sharp({create:{width:100,height:100,channels:3,background:'#191021'}}).png().toBuffer();
    await setFile(wrong);
    await frame.locator('#error').waitFor({state:'visible',timeout:30000});
    assert.match(await frame.locator('#error').textContent(),/1920/);
    // A language-load rejection used to leave the initialization promise pending.
    const packedWorker=await readFile('flutter_app/android/app/src/main/assets/tacet-scanner/ocr/worker.min.js','utf8');
    const model=await readFile('public/ocr/lang/eng.traineddata.gz');
    const embedded=packedWorker.match(/const encoded = '([A-Za-z0-9+/=]+)';/);
    assert.ok(embedded,'packaged English model exists');
    assert.deepEqual(Buffer.from(embedded[1],'base64'),model,'embedded model bytes unchanged');
    const broken=packedWorker.replace(embedded[0],"const encoded = '';");
    const failLanguage=route=>route.fulfill({status:200,contentType:'application/javascript',body:broken});
    await page.route('**/ocr/worker.min.js',failLanguage);
    await setFile(await card(5));
    await frame.locator('#error').waitFor({state:'visible',timeout:90000});
    assert.match(await frame.locator('#error').textContent(),/OCR|timed out/);
    assert.equal(await frame.locator('#retry').isEnabled(),true);
    assert.equal(await frame.locator('#reset').isEnabled(),true);
    await page.unroute('**/ocr/worker.min.js',failLanguage);
    let releaseWorker;
    const holdWorker=new Promise(resolve=>{releaseWorker=resolve;});
    const stallWorker=async route=>{await holdWorker;await route.abort().catch(()=>{});};
    await page.route('**/ocr/worker.min.js',stallWorker);
    try{
      await frame.locator('#retry').click();
      await frame.locator('#cancel').click();
      await frame.locator('#error').waitFor({state:'visible',timeout:15000});
      assert.match(await frame.locator('#error').textContent(),/cancelled/);
      assert.equal(await frame.locator('#retry').isEnabled(),true);
    }finally{
      releaseWorker();
      await page.unroute('**/ocr/worker.min.js',stallWorker);
    }
    await frame.locator('#retry').click();
    await frame.locator('#summary').waitFor({state:'visible',timeout:240000});
    assert.equal(await frame.locator('#summary').textContent(),'5 Echo slots processed');
    assert.match(await frame.locator('#identity').textContent(),/Hiyuki/);
    assert.equal(await frame.locator('#uid').inputValue(),'833333333');
    assert.equal(await frame.locator('#uid').getAttribute('readonly'),'');
    assert.equal(await frame.locator('#slots input').count(),35);
    for(const i of [1,2,3,4,5]){
      assert.equal(await frame.getByLabel('Echo '+i+' cost',{exact:true}).inputValue(),costs[i-1]);
      assert.equal(await frame.getByLabel('Echo '+i+' main stat',{exact:true}).inputValue(),'ATK');
      for(const j of [1,2,3,4,5]){
        const field=frame.getByLabel('Echo '+i+' substat '+j,{exact:true});
        assert.equal(await field.getAttribute('readonly'),'');
        assert.deepEqual(parseSubstat(await field.inputValue()),parseSubstat(stats[j-1]));
      }
    }
    await frame.locator('#ign').fill('Editable QA');
    assert.equal(await frame.locator('#ign').inputValue(),'Editable QA');
    assert.equal(await frame.locator('#uid').inputValue(),'833333333');
    assert.equal(await frame.locator('#slots img').count(),10);
    assert.ok(ocr.some(([url,status])=>url.includes('worker.min.js')&&status===200),'real local OCR worker requested');
    assert.equal(await frame.locator('#preview').isEnabled(),true);
    const result=page.waitForResponse(r=>new URL(r.url()).pathname==='/api/scan/identities'&&r.request().method()==='POST',{timeout:60000});
    await frame.locator('#preview').click();
    const response=await result;
    assert.equal(response.status(),200);
    assert.equal(response.headers()['x-tacet-environment'],'isolated-local');
    const payload=response.request().postDataJSON();
    assert.deepEqual(Object.keys(payload),['slots']);
    assert.equal(payload.slots.length,5);
    for(const s of payload.slots)assert.deepEqual(Object.keys(s).sort(),['cost','portrait','slot','sonata']);
    const body=await response.json();
    assert.equal(body.provisional,true);
    assert.equal(body.report.length,5);
    await frame.locator('#identities article').first().waitFor({state:'visible'});
    assert.equal(await frame.locator('#identities article').count(),5);
    assert.match(await frame.locator('#readiness').textContent(),/Preliminary only/);
    assert.ok(body.report.some(r=>!r.echo||!r.set),'blank synthetic portraits must not all be accepted');
    await page.screenshot({path:'flutter-stage-screenshots/scanner-mobile.png'});
    await frame.locator('#reset').click();
    await setFile(await largeCard());
    await frame.locator('#summary').waitFor({state:'visible',timeout:300000});
    assert.equal(await frame.locator('#uid').inputValue(),'833333333');
    assert.equal(await frame.locator('#slots input').count(),35);
    assert.equal(await frame.locator('#slots img').count(),10);
    await frame.locator('#reset').click();
    await setFile(await card(4));
    await frame.locator('#summary').waitFor({state:'visible',timeout:240000});
    assert.match(await frame.locator('#slots article').last().locator('h3').textContent(),/No equipped Echo detected/);
    assert.equal(await frame.locator('#preview').isEnabled(),false);
    assert.equal(await frame.locator('#slots input').count(),35);
    await page.screenshot({path:'flutter-stage-screenshots/scanner-incomplete.png'});
    assert.ok(!ocr.some(([url])=>url.includes('/ocr/lang/eng.traineddata.gz')),'embedded model must not require separate HTTP fetch');
    assert.deepEqual(external,[]);
    assert.deepEqual(errors,[]);
    console.log('PASS: standalone Android scanner package in Chromium, real local OCR, 35 locked fields, UID, editable IGN, ten crops, isolated identity preview, missing fifth slot rejection, no external requests, worker initialization failure recovery, large PNG compression');
  }catch(cause){
    await mkdir('flutter-stage-diagnostics',{recursive:true});
    try{await page.screenshot({path:'flutter-stage-diagnostics/scanner-failure.png'});}catch{}
    try{
      const diagnosticFrame=page;
      const snapshot=await diagnosticFrame.locator('main').evaluate(node=>({text:node.innerText,uid:node.querySelector('#uid')?.value,fields:Array.from(node.querySelectorAll('#slots input'),i=>({id:i.id,value:i.value})),status:node.querySelector('#status')?.textContent}),undefined,{timeout:5000});
      await writeFile('flutter-stage-diagnostics/scanner-state.json',JSON.stringify({snapshot,ocr,external,errors},null,2));
    }catch{}
    throw cause;
  }finally{await page.close();}
}
