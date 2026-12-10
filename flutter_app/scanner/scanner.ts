import {recognizeBuildCard,type RecognitionResult,type RecognizedField} from '../../src/lib/scanner/build-card-ocr';
import {prepareVerificationImage} from '../../src/lib/scanner/verification-image';
import {extractEchoVisuals} from '../../src/lib/scanner/portrait-regions';
import {validateEchoSlot} from '../../src/lib/scanner/stat-validation';
import {featuredResonators} from '../../src/lib/resonators';
import {ScanRuntime} from './runtime';
type Crop={slot:number;cost:number;portrait:string;sonata:string};
type Bridge={preview(body:string):string;connected():boolean};
type Candidate={key:string;name:string;difference:number};
type Match={key:string;difference:number;margin:number};
type Report={slot:number;cost:number;echo:string|null;set:string|null;problem:string|null;echoMatch:Match|null;setMatch:Match|null;echoCandidates:Candidate[];sonataCandidates:Candidate[]};
function record(value:unknown):value is Record<string,unknown>{return value!==null&&typeof value==='object'&&!Array.isArray(value);}
function isCandidate(value:unknown):value is Candidate{return record(value)&&typeof value.key==='string'&&typeof value.name==='string'&&typeof value.difference==='number'&&Number.isFinite(value.difference);}
function isMatch(value:unknown):value is Match|null{return value===null||record(value)&&typeof value.key==='string'&&typeof value.difference==='number'&&Number.isFinite(value.difference)&&typeof value.margin==='number'&&Number.isFinite(value.margin);}
function isReport(value:unknown,index:number):value is Report{
  return record(value)&&value.slot===index+1&&value.cost===crops[index]?.cost&&
    (value.echo===null||typeof value.echo==='string')&&(value.set===null||typeof value.set==='string')&&
    (value.problem===null||typeof value.problem==='string')&&isMatch(value.echoMatch)&&isMatch(value.setMatch)&&
    Array.isArray(value.echoCandidates)&&value.echoCandidates.every(isCandidate)&&Array.isArray(value.sonataCandidates)&&value.sonataCandidates.every(isCandidate);
}
function reportName(key:string|null,candidates:Candidate[]){return key?(candidates.find(c=>c.key===key)?.name??key):'Unresolved';}
function showReport(r:Report){
  const box=document.createElement('article');box.className='slot';
  box.append(text('h4','Echo '+r.slot+': '+reportName(r.echo,r.echoCandidates)),text('p','Sonata: '+reportName(r.set,r.sonataCandidates)));
  if(r.problem)box.append(text('p',r.problem,'issue'));
  const details=document.createElement('details');details.append(text('summary','Reference matching diagnostics'));
  for(const [label,match,candidates] of [['Echo',r.echoMatch,r.echoCandidates],['Sonata',r.setMatch,r.sonataCandidates]] as const){
    details.append(text('p',label+(match?' distance '+match.difference.toFixed(4)+' · margin '+match.margin.toFixed(4):' unresolved')+' (distance, not probability)'));
    for(const c of candidates)details.append(text('p',c.name+' · distance '+c.difference.toFixed(4),'raw'));
  }
  box.append(details);el('identities').append(box);
}
const native=(window as Window & {TacetNativeScanner?:Bridge}).TacetNativeScanner;
const el=<T extends HTMLElement>(id:string)=>document.getElementById(id) as T;
const file=el<HTMLInputElement>('file'),source=el<HTMLImageElement>('source'),results=el('results'),progress=el<HTMLProgressElement>('progress'),retry=el<HTMLButtonElement>('retry'),reset=el<HTMLButtonElement>('reset'),preview=el<HTMLButtonElement>('preview');
let selected:File|null=null,objectUrl='',busy=false,recognition:RecognitionResult|null=null,crops:Crop[]=[];
let active:ScanRuntime|null=null;
const cancelScan=el<HTMLButtonElement>('cancel');
const allowed=new Set(['image/png','image/jpeg','image/webp']);
function text(tag:string,value:string,cls?:string){const node=document.createElement(tag);node.textContent=value;if(cls)node.className=cls;return node;}
function status(value:string){el('status').textContent=value;}
function error(value:string){el('error').textContent=value;el('error').hidden=!value;}
function revoke(){if(objectUrl)URL.revokeObjectURL(objectUrl);objectUrl='';source.removeAttribute('src');source.hidden=true;}
function controls(){cancelScan.disabled=active===null;file.disabled=busy;retry.disabled=busy||!selected;reset.disabled=busy||!selected;preview.disabled=busy||!recognition||crops.length!==5||recognition.slots.some(s=>validateEchoSlot(s).length>0)||!!native&&!native.connected();}
function clear(){selected=null;recognition=null;crops=[];revoke();results.hidden=true;el('slots').replaceChildren();el('identities').replaceChildren();el<HTMLInputElement>('ign').value='';el<HTMLInputElement>('uid').value='';error('');status('Choose a screenshot to begin.');file.value='';controls();}
function field(label:string,value:RecognizedField){const box=document.createElement('div');const id='stat-'+label.replace(/\s+/g,'-');const l=text('label',label) as HTMLLabelElement;l.htmlFor=id;const input=document.createElement('input');input.id=id;input.value=value.value;input.readOnly=true;box.append(l,input);if(value.raw!==value.value||value.autoRecovered)box.append(text('p','OCR: '+(value.raw||'Unreadable')+' → '+value.value,'raw'));return box;}
function show(r:RecognitionResult){
  const list=el('slots');list.replaceChildren();
  const valid=r.slots.flatMap(validateEchoSlot);
  const known=featuredResonators.some(c=>c.name===r.identity.character);
  el('summary').textContent=r.slots.length+' Echo slots processed';
  el('identity').textContent='Resonator: '+(r.identity.character||'Not read')+(known?'':' · needs review');
  el<HTMLInputElement>('ign').value=r.identity.ign;
  el<HTMLInputElement>('uid').value=r.identity.uid;
  el('validation').textContent=(valid.length?valid.length+' stat checks need attention. Rescan; do not invent values.':'All local stat checks passed.')+(!r.identity.uid||!known?' Player/Resonator evidence needs attention.':'');
  for(const s of r.slots){
    const card=document.createElement('article');card.className='slot';
    card.append(text('h3','Echo '+s.slot+(s.presence==='empty'?' — No equipped Echo detected':'')));
    const crop=crops[s.slot-1];if(crop){const images=document.createElement('div');images.className='visuals';for(const [type,data] of [['portrait',crop.portrait],['Sonata icon',crop.sonata]]){const img=document.createElement('img');img.alt='Extracted Echo '+s.slot+' '+type;img.src=data;images.append(img);}card.append(images);}
    card.append(field('Echo '+s.slot+' cost',s.cost),field('Echo '+s.slot+' main stat',s.mainStat));
    s.substats.forEach((v,i)=>card.append(field('Echo '+s.slot+' substat '+(i+1),v)));
    for(const issue of validateEchoSlot(s))card.append(text('p',issue.message,'issue'));
    list.append(card);
  }
  el('warning-list').replaceChildren(...r.warnings.map(w=>text('li',w)));
  el('warnings').hidden=!r.warnings.length;
  el('readiness').textContent=native&&!native.connected()?'Disconnected: local OCR is available; server identity preview requires isolated staging.':'Not checked.';
  el('identities').replaceChildren();results.hidden=false;
}
async function scan(){
  if(busy||!selected)return;
  busy=true;recognition=null;crops=[];results.hidden=true;error('');progress.hidden=false;progress.value=0;controls();
  const runtime=new ScanRuntime(status,!!native);active=runtime;controls();
  try{
    runtime.update('Reading selected file…');
    // Materialize the picker-backed File before OCR. The exact bytes, MIME
    // type, name and last-modified time are preserved; no extra conversion.
    const original=selected;
    const bytes=await runtime.wait(original.arrayBuffer());
    runtime.check();
    if(bytes.byteLength!==original.size)throw Error('Screenshot could not be read completely.');
    selected=new File([bytes],original.name,{type:original.type,lastModified:original.lastModified});
    revoke();objectUrl=URL.createObjectURL(selected);source.src=objectUrl;source.hidden=false;
    runtime.update('Preparing screenshot evidence…');
    const evidence=await runtime.wait(prepareVerificationImage(selected));
    runtime.check();
    const r=await runtime.wait(recognizeBuildCard(evidence,p=>{
      if(runtime.signal.aborted)return;
      progress.max=p.total;progress.value=Math.min(p.completed,p.total);runtime.update(p.label);
    },{createWorker:runtime.create,onStage:label=>runtime.update(label)}));
    runtime.check();runtime.update('Extracting Echo and Sonata crops…');
    const bitmap=await runtime.wait(createImageBitmap(evidence));
    try{runtime.check();crops=extractEchoVisuals(bitmap,bitmap.width,bitmap.height).map((v,i)=>({slot:i+1,cost:Number(r.slots[i].cost.value),portrait:v.portrait.toDataURL('image/png'),sonata:v.sonata.toDataURL('image/png')}));}finally{bitmap.close();}
    recognition=r;show(r);progress.value=progress.max;status('Scan complete. Review the source values.');
  }catch(cause){error(cause instanceof Error?cause.message:'Screenshot scan failed. Retry or select another card.');status('Scan failed.');}
  finally{runtime.dispose();active=null;busy=false;progress.hidden=true;controls();}
}
function choose(candidate?:File){
  if(!candidate||busy)return;
  if(!allowed.has(candidate.type)||candidate.size===0||candidate.size>10*1024*1024){error('Choose a PNG, JPEG or WebP screenshot, up to 10 MiB.');file.value='';return;}
  revoke();selected=candidate;void scan();
}
async function checkIdentities(){
  if(preview.disabled||busy)return;
  busy=true;controls();el('identities').replaceChildren();el('readiness').textContent='Checking reference identities…';
  try{
    const body=JSON.stringify({slots:crops});if(new TextEncoder().encode(body).length>2100000)throw Error('Image crops exceed the preview limit.');
    let data:unknown;
    if(native){await new Promise<void>(resolve=>requestAnimationFrame(()=>requestAnimationFrame(()=>resolve())));data=JSON.parse(native.preview(body));}
    else{
      const health=await fetch('/api/health',{redirect:'error',cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(10000)});
      if(!health.ok||health.headers.get('x-tacet-environment')!=='isolated-local'||(await health.json()).database!=='ready')throw Error('Isolated backend unavailable.');
      const response=await fetch('/api/scan/identities',{method:'POST',headers:{'Content-Type':'application/json'},body,redirect:'error',credentials:'omit',cache:'no-store',signal:AbortSignal.timeout(30000)});
      if(!response.ok||response.headers.get('x-tacet-environment')!=='isolated-local')throw Error('Identity preview unavailable.');
      data=await response.json();
    }
    if(!record(data)||data.provisional!==true||!Array.isArray(data.report)||data.report.length!==5||!data.report.every(isReport))throw Error('Unexpected identity preview response.');
    const report=data.report as Report[];
    for(const r of report)showReport(r);
    el('readiness').textContent='Preliminary only · '+report.filter(r=>r.echo).length+'/5 Echoes · '+report.filter(r=>r.set).length+'/5 Sonatas. Final verification is server-side.';
  }catch{el('readiness').textContent='Identity preview unavailable. OCR results are retained; retry when isolated staging is connected.';}
  finally{busy=false;controls();}
}
file.addEventListener('change',()=>choose(file.files?.[0]));retry.addEventListener('click',()=>void scan());reset.addEventListener('click',clear);preview.addEventListener('click',()=>void checkIdentities());
document.addEventListener('paste',e=>{const item=Array.from(e.clipboardData?.items??[]).find(i=>allowed.has(i.type));const f=item?.getAsFile();if(f&&!busy){e.preventDefault();choose(f);}});
document.addEventListener('dragover',e=>e.preventDefault());document.addEventListener('drop',e=>{e.preventDefault();choose(e.dataTransfer?.files[0]);});
cancelScan.addEventListener('click',()=>active?.cancel());
window.addEventListener('pagehide',()=>{active?.cancel();revoke();});controls();
