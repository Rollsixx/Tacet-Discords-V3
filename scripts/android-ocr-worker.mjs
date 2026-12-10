// Android-only transport adapter for the pinned Tesseract.js worker.
// Preserve the original compressed language bytes and upstream worker.
import assert from 'node:assert/strict';

export function packageAndroidWorker(worker,language){
  assert.ok(typeof worker==='string'&&worker.length>0);
  assert.ok(Buffer.isBuffer(language)&&language.length>2&&language[0]===31&&language[1]===139,'Expected original gzip model');
  const prelude=[
    ';(function(){',
    "  'use strict';",
    "  const encoded = '"+language.toString('base64')+"';",
    "  const languageUrl = new URL('/ocr/lang/eng.traineddata.gz', self.location.href).href;",
    '  const originalFetch = self.fetch.bind(self);',
    '  self.fetch = async function(input, init){',
    "    const url = new URL(typeof input === 'string' ? input : input instanceof URL ? input.href : input.url, self.location.href);",
    "    const method = String(init?.method ?? (typeof input === 'object' ? input.method : undefined) ?? 'GET').toUpperCase();",
    "    if(url.href !== languageUrl || method !== 'GET') return originalFetch(input, init);",
    "    if(!encoded) throw new Error('Packaged English OCR language data is missing');",
    '    const raw = atob(encoded);',
    '    const bytes = new Uint8Array(raw.length);',
    '    for(let i=0;i<raw.length;i++) bytes[i]=raw.charCodeAt(i);',
    "    return new Response(bytes,{status:200,headers:{'Content-Type':'application/octet-stream'}});",
    '  };',
    '})();',
    '',
  ].join('\n');
  return prelude+worker;
}
