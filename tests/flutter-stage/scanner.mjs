import assert from 'node:assert/strict';
import sharp from 'sharp';
import {parseSubstat} from '../../src/lib/scanner/stat-validation.ts';

const xml=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;');
const label=(x,y,size,value,fill='#ffffff')=>'<text x="'+x+'" y="'+y+'" font-family="DejaVu Sans" font-size="'+size+'" fill="'+fill+'">'+xml(value)+'</text>';
const costs=['4','3','1','1','1'];
const stats=['ATK 40','DEF 60','HP 320','Crit. Rate 6.3%','Crit. DMG 15%'];
async function card(slots){
  const header=label(70,63,39,'Hiyuki LV.90')+label(17,106,19,'Player ID: QA Player','#e9d2a1')+label(17,131,17,'UID:','#e9d2a1')+label(58,129,17,'833333333','#e9d2a1');
  const fields=Array.from({length:slots},(_,i)=>{
    const x=i*374;
    return label(338+x,693,20,costs[i])+label(218+x,742,20,'ATK')+[902,940,972,1006,1041].map((y,j)=>label(68+x,y,20,stats[j])).join('');
  }).join('');
  return sharp(Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080"><rect width="1920" height="1080" fill="#191021"/>'+header+fields+'</svg>')).png().toBuffer();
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
    const navigation=await page.goto(stage.origin+'/import',{waitUntil:'domcontentloaded'});
    assert.equal(navigation.status(),200);
    const frame=page.frameLocator('iframe[title="Tacet build scanner"]');
    await frame.locator('#file').waitFor({state:'visible',timeout:90000});
    await page.locator('#tacet-startup').waitFor({state:'detached',timeout:30000});
    assert.equal(await frame.locator('#file').getAttribute('accept'),'image/png,image/jpeg,image/webp');
    const setFile=buffer=>frame.locator('#file').setInputFiles({name:'synthetic-qa.png',mimeType:'image/png',buffer});
    const wrong=await sharp({create:{width:100,height:100,channels:3,background:'#191021'}}).png().toBuffer();
    await setFile(wrong);
    await frame.locator('#error').waitFor({state:'visible',timeout:30000});
    assert.match(await frame.locator('#error').textContent(),/1920/);
    await setFile(await card(5));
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
    await setFile(await card(4));
    await frame.locator('#summary').waitFor({state:'visible',timeout:240000});
    assert.match(await frame.locator('#slots article').last().locator('h3').textContent(),/No equipped Echo detected/);
    assert.equal(await frame.locator('#preview').isEnabled(),false);
    assert.equal(await frame.locator('#slots input').count(),35);
    await page.screenshot({path:'flutter-stage-screenshots/scanner-incomplete.png'});
    assert.deepEqual(external,[]);
    assert.deepEqual(errors,[]);
    console.log('PASS: compiled Flutter import route, real local OCR, 35 locked fields, UID, editable IGN, ten crops, isolated identity preview, missing fifth slot rejection, no external requests and branded startup dismissal');
  }finally{await page.close();}
}
