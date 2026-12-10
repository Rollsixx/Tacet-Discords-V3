// Local-only development gateway; no remote DB, no production secrets.
import assert from 'node:assert/strict';
import {randomBytes} from 'node:crypto';
import {existsSync,createReadStream} from 'node:fs';
import {mkdtemp,rm,stat} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join,resolve,sep,extname} from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {createServer,request} from 'node:http';
import {createServer as createNetServer} from 'node:net';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {setTimeout as delay} from 'node:timers/promises';
const root=resolve(fileURLToPath(new URL('..',import.meta.url)));
const scannerRoot=join(root,'flutter_app','android','app','src','main','assets','tacet-scanner');
const port=3210;
const marker='isolated-local';
const allowedEnv=['PATH','Path','HOME','USERPROFILE','SystemRoot','SYSTEMROOT','WINDIR','TEMP','TMP','TMPDIR','LANG','LC_ALL'];
const mime={'.html':'text/html; charset=utf-8','.js':'application/javascript','.mjs':'application/javascript','.json':'application/json','.wasm':'application/wasm','.css':'text/css','.png':'image/png','.svg':'image/svg+xml','.webp':'image/webp','.ttf':'font/ttf','.otf':'font/otf','.woff2':'font/woff2','.ico':'image/x-icon'};

export function checkSafety(env=process.env,dir=root){
  assert.notEqual(env.VERCEL,'1','Vercel runtime is forbidden');
  assert.ok(!env.TURSO_DATABASE_URL && !env.TURSO_AUTH_TOKEN && !env.MODERATOR_TOKEN,
    'Remove database/moderator environment variables; staging creates its own');
  for(const name of ['.env','.env.local','.env.production','.env.production.local','.env.development','.env.development.local','.env.test','.env.test.local']){
    assert.ok(!existsSync(join(dir,name)), 'Remove '+name+' or use a clean development worktree');
  }
}
export function localHost(host){
  if(host==='127.0.0.1')return true;
  const parts=host.split('.');
  if(parts.length!==4||parts.some(x=>!/^(0|[1-9][0-9]{0,2})$/.test(x)||Number(x)>255))return false;
  const [a,b]=parts.map(Number);
  return a===10||(a===172&&b>=16&&b<=31)||(a===192&&b===168);
}
const allowedGet=new Set(['/api/health','/api/public/home','/api/public/players','/api/public/builds','/api/public/leaderboards','/api/public/game-catalog','/api/moderation','/api/admin/medal-eligibility','/api/hall-of-fame','/api/hall-of-fame/overlay','/api/hall-of-fame/hero-banner']);
const allowedPost=new Set(['/api/submissions','/api/scan/identities','/api/moderation','/api/admin/medal-eligibility']);
function allowedApi(method,path){
  if(method==='GET'||method==='HEAD')return allowedGet.has(path)||/^\/api\/hall-of-fame\/artwork\/[a-z0-9]+(?:-[a-z0-9]+)*$/.test(path)||/^\/api\/public\/submission-status\/[a-f0-9-]{36}$/i.test(path)||/^\/api\/assets\/[a-zA-Z0-9_-]+$/.test(path);
  return method==='POST'&&allowedPost.has(path);
}
function json(res,status,value){
  res.writeHead(status,{'Content-Type':'application/json','Cache-Control':'no-store'});
  res.end(JSON.stringify(value));
}
async function listen(server,p,host){
  server.listen(p,host);
  await once(server,'listening');
}
async function freePort(){
  const s=createNetServer();
  await listen(s,0,'127.0.0.1');
  const p=s.address().port;
  await new Promise((r,j)=>s.close(e=>e?j(e):r()));
  return p;
}
export async function startFlutterStage({host='127.0.0.1',allowLan=false}={}){
  checkSafety();
  assert.ok(localHost(host),'Only loopback or private IPv4 addresses permitted');
  assert.ok(host==='127.0.0.1'||allowLan,'LAN requires explicit opt-in');
  const guard=JSON.parse(await (await import('node:fs/promises')).readFile(join(root,'vercel.json'),'utf8'));
  assert.equal(guard.git?.deploymentEnabled,false,'Deployment guard required');
  assert.ok(existsSync(join(root,'.next','BUILD_ID')),'Run npm run build first');
  assert.ok(existsSync(join(scannerRoot,'scanner-engine','index.html')),'Run Android bootstrap and node scripts/prepare-flutter-scanner.mjs first');
  const dir=await mkdtemp(join(tmpdir(),'tacet-flutter-stage-'));
  const token=randomBytes(32).toString('hex');
  const dbPath=join(dir,'stage.db');
  const origin='http://'+host+':'+port;
  let child,server,closed=false;
  async function close(){
    if(closed)return;closed=true;
    if(server?.listening){server.closeAllConnections();await new Promise(r=>server.close(r));}
    if(child&&child.exitCode===null&&child.signalCode===null){
      const exit=once(child,'exit');child.kill();
      const timeout=setTimeout(()=>child.kill('SIGKILL'),4000);
      try{await exit;}finally{clearTimeout(timeout);}
    }
    await rm(dir,{recursive:true,force:true});
  }
  try{
    const {createClient}=await import('@libsql/client');
    const {migrate}=await import('../src/lib/server/database.ts');
    const db=createClient({url:'file:'+dbPath});
    try{await migrate(db);}finally{db.close();}
    const internal=await freePort();
    // Explicit allowlist; never propagate arbitrary credentials or env files.
    const env=Object.fromEntries(allowedEnv.filter(k=>process.env[k]!==undefined).map(k=>[k,process.env[k]]));
    Object.assign(env,{NODE_ENV:'production',TURSO_DATABASE_URL:'file:'+dbPath,
      TURSO_AUTH_TOKEN:'',ALLOW_LOCAL_DATABASE:'true',MODERATOR_TOKEN:token,
      APP_ORIGIN:origin,NEXT_TELEMETRY_DISABLED:'1'});
    child=spawn(process.execPath,[join(root,'node_modules/next/dist/bin/next'),'start','-p',String(internal),'--hostname','127.0.0.1'],{cwd:root,env,stdio:['ignore','inherit','inherit']});
    let spawnError;
    child.on('error',e=>{spawnError=e;});
    let ready=false;
    for(let i=0;i<120;i++){
      if(spawnError)throw spawnError;
      if(child.exitCode!==null)throw Error('Isolated Next server exited');
      try{
        const r=await fetch('http://127.0.0.1:'+internal+'/api/health',{signal:AbortSignal.timeout(1000),redirect:'error'});
        if(r.ok&&(await r.json()).database==='ready'){ready=true;break;}
      }catch{}
      await delay(250);
    }
    assert.ok(ready,'Isolated backend health timeout');
    server=createServer(async(req,res)=>{
      res.setHeader('X-Tacet-Environment',marker);
      res.setHeader('X-Content-Type-Options','nosniff');
      const canonicalHost=host+':'+port;
      if(req.headers.host!==canonicalHost && !(host==='127.0.0.1'&&req.headers.host==='localhost:'+port)){
        json(res,403,{error:'Unexpected staging host'});return;
      }
      try{
        const u=new URL(req.url,origin);
        if(u.origin!==origin){json(res,403,{error:'Invalid origin'});return;}
        const pathname=decodeURIComponent(u.pathname);
        if(pathname.startsWith('/api/')){
          if(!allowedApi(req.method,pathname)){json(res,403,{error:'Route disabled in staging'});return;}
          // Keep real origin checks. No CORS headers, external proxy or redirects.
          // localhost alias is read-only for writes unless canonical origin matches.
          const headers={...req.headers,host:'127.0.0.1:'+internal};
          for(const key of ['connection','upgrade','proxy-authorization','forwarded','x-forwarded-host','x-forwarded-proto','x-forwarded-for'])delete headers[key];
          const upstream=request({hostname:'127.0.0.1',port:internal,path:u.pathname+u.search,method:req.method,headers},incoming=>{
            if((incoming.statusCode||500)>=300&&(incoming.statusCode||500)<400){incoming.resume();json(res,502,{error:'Upstream redirect blocked'});return;}
            const h={...incoming.headers,'x-tacet-environment':marker,'cache-control':'no-store'};
            delete h.location;delete h.connection;delete h['set-cookie'];
            res.writeHead(incoming.statusCode||502,h);
            incoming.pipe(res);
          });
          upstream.on('error',()=>{if(!res.headersSent)json(res,502,{error:'Isolated backend unavailable'});else res.destroy();});
          req.on('aborted',()=>upstream.destroy());
          req.pipe(upstream);return;
        }
        if(req.method!=='GET'&&req.method!=='HEAD'){json(res,405,{error:'Read-only static files'});return;}
        // Serve the exact Android scanner bundle for isolated OCR tests only.
        // No Flutter Web frontend, SPA fallback or arbitrary filesystem paths.
        if(!/^\/(?:scanner-engine\/(?:index\.html|scanner\.js|scanner\.css)|ocr\/(?:worker\.min\.js|core\/[a-zA-Z0-9._-]+|lang\/eng\.traineddata\.gz))$/.test(pathname)||pathname.includes('..')){
          json(res,404,{error:'Static route disabled'});return;
        }
        const target=resolve(scannerRoot,'.'+pathname);
        if(!target.startsWith(scannerRoot+sep)){json(res,403,{error:'Invalid file path'});return;}
        const info=await stat(target).catch(()=>null);
        if(!info?.isFile()){json(res,404,{error:'File missing'});return;}
        res.writeHead(200,{'Content-Type':mime[extname(target)]||'application/octet-stream','Content-Length':info.size,'Cache-Control':'no-store'});
        if(req.method==='HEAD'){res.end();return;}
        createReadStream(target).on('error',()=>res.destroy()).pipe(res);
      }catch{if(!res.headersSent)json(res,400,{error:'Invalid request'});else res.destroy();}
    });
    await listen(server,port,host);
    return {origin,token,dbPath,close};
  }catch(e){await close();throw e;}
}

if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
  checkSafety();
  if(process.argv.includes('--check'))console.log('PASS: no production environment credentials or dotenv files');
  else{
    const host=process.env.TACET_STAGE_HOST||'127.0.0.1';
    const stage=await startFlutterStage({host,allowLan:process.argv.includes('--allow-lan')});
    console.log('Isolated Flutter staging: '+stage.origin+' (temporary test database; no production access)');
    if(host!=='127.0.0.1')console.log('LAN HTTP is for synthetic/test data only; do not port-forward or expose publicly.');
    for(const signal of ['SIGINT','SIGTERM'])process.once(signal,async()=>{await stage.close();process.exit(0);});
  }
}
