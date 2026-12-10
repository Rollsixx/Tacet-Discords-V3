// A real Android WebView smoke test via debug-only DevTools, not desktop Chromium.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdir,writeFile} from 'node:fs/promises';
import {card,largeCard} from './scanner.mjs';
import {parseSubstat} from '../../src/lib/scanner/stat-validation.ts';
const pkg='com.rollsixx.tacet_discords_dev';
const adb=(...args)=>execFileSync('adb',args,{encoding:'utf8',timeout:30000}).trim();
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
async function until(fn,description,ms=90000){
  const end=Date.now()+ms;let last;
  while(Date.now()<end){
    try{const value=await fn();if(value)return value;}catch(e){last=e;}
    await sleep(500);
  }
  throw Error('Timed out: '+description+(last?' ('+last.message+')':''));
}
let port,ws,serial=0;
const pending=new Map();
async function call(method,params={}){
  const id=++serial;
  return new Promise((resolve,reject)=>{
    const timer=setTimeout(()=>{pending.delete(id);reject(Error('CDP timeout: '+method));},30000);
    pending.set(id,{resolve,reject,timer});
    ws.send(JSON.stringify({id,method,params}));
  });
}
async function evaluate(expression){
  const r=await call('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});
  if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description??r.exceptionDetails.text);
  return r.result.value;
}
async function screenshot(path){
  const bytes=execFileSync('adb',['exec-out','screencap','-p'],{timeout:30000,maxBuffer:20*1024*1024});
  await writeFile(path,bytes);
}
async function choose(bytes,name){
  const base64=bytes.toString('base64');
  // Transfer in bounded CDP messages to avoid a multi-megabyte WebSocket frame.
  await evaluate('window.__qaImageParts=[]; true');
  for(let i=0;i<base64.length;i+=120000){
    await evaluate('window.__qaImageParts.push('+JSON.stringify(base64.slice(i,i+120000))+'); true');
  }
  await evaluate('(()=>{const raw=atob(window.__qaImageParts.join(""));delete window.__qaImageParts;const bytes=Uint8Array.from(raw,c=>c.charCodeAt(0));const dt=new DataTransfer();dt.items.add(new File([bytes],'+JSON.stringify(name)+',{type:"image/png"}));const input=document.getElementById("file");input.files=dt.files;input.dispatchEvent(new Event("change",{bubbles:true}));return true;})()');
}
async function waitResult(){
  const end=Date.now()+320000;
  let last='';
  while(Date.now()<end){
    const r=await evaluate('({done:!document.getElementById("results").hidden,error:document.getElementById("error").hidden?"":document.getElementById("error").textContent,status:document.getElementById("status").textContent})');
    if(r.error)throw Error(r.error+' / '+r.status);
    if(r.done)return r;
    if(r.status!==last){last=r.status;console.log('Android OCR stage:',last);}
    await sleep(500);
  }
  throw Error('Actual Android OCR timed out at '+last);
}
await mkdir('flutter-stage-diagnostics',{recursive:true});
try{
  adb('shell','am','force-stop',pkg);
  adb('logcat','-c');
  adb('shell','am','start','-W','-n',pkg+'/.MainActivity');
  // Confirm that the actual APK rendered and dismissed its branded Flutter frame.
  await until(()=>{
    const log=adb('logcat','-d','-s','flutter:I');
    return log.includes('TACET_STARTUP_FRAME:visible')&&log.includes('TACET_STARTUP_FRAME:dismissed');
  },'branded startup frames',30000);
  await screenshot('flutter-stage-diagnostics/android-home-after-startup.png');
  console.log('PASS: actual Android startup branding frame rendered and dismissed');
  adb('shell','am','force-stop',pkg);
  adb('shell','am','start','-W','-n',pkg+'/.MainActivity','--es','route','/import');
  const pid=await until(()=>adb('shell','pidof',pkg).split(' ')[0],'Android process');
  port=adb('forward','tcp:0','localabstract:webview_devtools_remote_'+pid);
  assert.match(port,/^\d+$/);
  const target=await until(async()=>{
    const list=await (await fetch('http://127.0.0.1:'+port+'/json/list',{signal:AbortSignal.timeout(5000)})).json();
    return list.find(t=>t.url.includes('/scanner-engine/index.html')&&t.webSocketDebuggerUrl);
  },'embedded scanner WebView');
  const endpoint=new URL(target.webSocketDebuggerUrl);endpoint.hostname='127.0.0.1';endpoint.port=port;
  ws=new WebSocket(endpoint);
  await new Promise((resolve,reject)=>{
    const timer=setTimeout(()=>reject(Error('WebView DevTools connection timed out')),15000);
    ws.addEventListener('open',()=>{clearTimeout(timer);resolve();},{once:true});
    ws.addEventListener('error',()=>{clearTimeout(timer);reject(Error('WebView DevTools connection failed'));},{once:true});
  });
  ws.addEventListener('message',event=>{
    const m=JSON.parse(String(event.data));
    if(m.method==='Runtime.consoleAPICalled'&&m.params.args?.some(a=>String(a.value??'').includes('TACET_OCR_ENGINE_ERROR:'))){
      console.log('Android OCR engine detail:',m.params.args.map(a=>String(a.value??a.description??'')).join(' ').slice(0,700));
    }
    const p=pending.get(m.id);if(!p)return;
    pending.delete(m.id);clearTimeout(p.timer);
    if(m.error)p.reject(Error(m.error.message));else p.resolve(m.result);
  });
  await call('Runtime.enable');
  await until(()=>evaluate('!!document.getElementById("file") && !document.getElementById("file").disabled'),'scanner input ready');
  assert.equal(await evaluate('typeof window.TacetNativeScanner'),'object');
  assert.equal(await evaluate('window.TacetNativeScanner.connected()'),false);
  assert.equal(adb('shell','settings','get','global','airplane_mode_on'),'1');
  assert.equal(await evaluate('typeof Worker === "function" && typeof WebAssembly === "object"'),true);
  // Actual APK's asset server, exact image-preparation and OCR code, no backend.
  await choose(await largeCard(),'qa-large.png');
  await waitResult();
  assert.equal(await evaluate('document.getElementById("uid").value'),'833333333');
  assert.match(await evaluate('document.getElementById("identity").textContent'),/Hiyuki/);
  assert.equal(await evaluate('document.querySelectorAll("#slots input").length'),35);
  assert.equal(await evaluate('document.querySelectorAll("#slots img").length'),10);
  const fields=await evaluate('Array.from(document.querySelectorAll("#slots input"),i=>({value:i.value,locked:i.readOnly}))');
  for(let i=0;i<5;i++){
    assert.equal(fields[i*7].value,['4','3','1','1','1'][i]);
    assert.equal(fields[i*7+1].value,'ATK');
    for(let j=0;j<5;j++)assert.deepEqual(parseSubstat(fields[i*7+j+2].value),parseSubstat(['ATK 40','DEF 60','HP 320','Crit. Rate 6.3%','Crit. DMG 15%'][j]));
  }
  assert.ok(fields.every(f=>f.locked));
  assert.equal(await evaluate('document.getElementById("preview").disabled'),true);
  assert.match(await evaluate('document.getElementById("readiness").textContent'),/Disconnected/);
  await screenshot('flutter-stage-diagnostics/android-scanner-complete.png');
  await evaluate('document.getElementById("reset").click(); true');
  await choose(await card(4),'qa-incomplete.png');
  await waitResult();
  assert.match(await evaluate('document.querySelector("#slots article:last-child h3").textContent'),/No equipped Echo detected/);
  assert.equal(await evaluate('document.getElementById("preview").disabled'),true);
  await screenshot('flutter-stage-diagnostics/android-scanner-incomplete.png');
  console.log('PASS: installed Android APK, actual WebView, offline large PNG OCR, all 35 locked fields, ten crops, reset and incomplete build.');
}catch(e){
  try{if(ws?.readyState===WebSocket.OPEN)console.log('Android scanner state:',await evaluate('({status:document.getElementById("status")?.textContent,error:document.getElementById("error")?.textContent})'));}catch{}
  try{await screenshot('flutter-stage-diagnostics/android-scanner-failure.png');}catch{}
  throw e;
}finally{
  for(const p of pending.values()){clearTimeout(p.timer);p.reject(Error('DevTools closed'));}
  pending.clear();
  ws?.close();
  if(port)try{adb('forward','--remove','tcp:'+port);}catch{}
}
