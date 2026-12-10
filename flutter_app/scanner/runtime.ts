import {createWorker} from 'tesseract.js';

// The pinned v7 factory spawns its Worker synchronously before returning its
// initialization promise. Capture that handle only during the factory call,
// so even a failed language load can be terminated before retrying.
export class ScanRuntime {
  private readonly controller=new AbortController();
  private readonly workers=new Set<Worker>();
  private watchdog:number;
  private started=performance.now();
  private last=this.started;
  private stage='Reading selected file';
  constructor(private readonly onStatus:(s:string)=>void){
    this.watchdog=window.setInterval(()=>{
      const now=performance.now();
      if(now-this.started>300000||now-this.last>75000)
        this.cancel(this.stage+' timed out. Retry the scan or select the image again.');
    },1000);
    this.controller.signal.addEventListener('abort',()=>this.terminate(),{once:true});
  }
  get signal(){return this.controller.signal;}
  check(){if(this.signal.aborted)throw this.signal.reason;}
  update(label:string){
    this.check();this.stage=label;this.last=performance.now();this.onStatus(label);
  }
  cancel(message='Scan cancelled. Retry or choose another screenshot.'){
    if(!this.signal.aborted)this.controller.abort(new Error(message));
  }
  private terminate(){for(const worker of this.workers)worker.terminate();this.workers.clear();}
  dispose(){clearInterval(this.watchdog);this.terminate();}
  wait<T>(operation:Promise<T>):Promise<T>{
    if(this.signal.aborted){void operation.catch(()=>{});return Promise.reject(this.signal.reason);}
    return new Promise<T>((resolve,reject)=>{
      const abort=()=>reject(this.signal.reason);
      this.signal.addEventListener('abort',abort,{once:true});
      operation.then(resolve,reject).finally(()=>this.signal.removeEventListener('abort',abort));
    });
  }
  readonly create:typeof createWorker=(langs,oem,options,config)=>{
    this.check();
    const Original=window.Worker;
    const owner=this;
    // Only the pinned factory's synchronous construction is intercepted.
    window.Worker=class extends Original {
      constructor(url:string|URL,opts?:WorkerOptions){
        super(url,opts);owner.workers.add(this);
        this.addEventListener('error',()=>owner.cancel('OCR worker failed to start. Retry the scan.'));
        this.addEventListener('messageerror',()=>owner.cancel('OCR worker returned unreadable data. Retry the scan.'));
      }
    };
    let pending:ReturnType<typeof createWorker>;
    try{
      pending=createWorker(langs,oem,{
        ...options,
        cacheMethod:'none',
        corePath:'/ocr/core/tesseract-core-lstm.wasm.js',
        langPath:new URL('/ocr/lang',window.location.origin).href,
        logger:m=>{
          if(!this.signal.aborted){
            const label=typeof m.status==='string'?m.status:'Initializing OCR';
            const percent=Number.isFinite(m.progress)?' '+Math.round(m.progress*100)+'%':'';
            this.update('OCR: '+label+percent);
          }
        },
        errorHandler:cause=>{
          console.error('TACET_OCR_ENGINE_ERROR:',String(cause).slice(0,500));
          this.cancel(this.stage+' failed. The OCR engine could not load or process the image. Retry the scan.');
        },
      },config);
    }finally{window.Worker=Original;}
    return this.wait(pending);
  };
}
