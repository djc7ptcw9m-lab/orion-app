/* Versión local: los datos viven en este dispositivo. No hay servidor, cuenta ni modelo externo */
(()=>{window.ORION_CASA=true;try{localStorage.setItem('orion-solo','si')}catch{}
const abre=(()=>{let p;return()=>p||=new Promise((ok,no)=>{const r=indexedDB.open('orion-datos',1);r.onupgradeneeded=()=>r.result.createObjectStore('d');r.onsuccess=()=>ok(r.result);r.onerror=()=>no({code:'unavailable',message:'Este navegador no permite guardar datos.'})})})();
const pide=r=>new Promise((ok,no)=>{r.onsuccess=()=>ok(r.result);r.onerror=()=>no({code:'unavailable',message:String(r.error?.message||'')})}),al=async m=>(await abre()).transaction('d',m).objectStore('d'),copia=x=>x===undefined?x:JSON.parse(JSON.stringify(x));
const subs=new Set,canal='BroadcastChannel'in window?new BroadcastChannel('orion-datos'):null,avisa=()=>{for(const f of subs)f()};if(canal)canal.onmessage=avisa;
const escribe=async(k,v)=>{const o=await al('readwrite');await pide(v===null?o.delete(k):o.put(v,k));setTimeout(avisa);canal?.postMessage(1)};
const db={doc:k=>({async get(){const v=await pide((await al('readonly')).get(k));return{exists:v!==undefined,data:()=>copia(v),metadata:{fromCache:false}}},set:v=>escribe(k,copia(v)),delete:()=>escribe(k,null)}),
 collection:c=>({onSnapshot(ok,no){const f=async()=>{try{const R=IDBKeyRange.bound(c+'/',c+'/\uffff'),L=await pide((await al('readonly')).getAll(R));ok({docs:L.map(v=>({data:()=>copia(v)}))})}catch(e){no?.(e)}};subs.add(f);f();return()=>subs.delete(f)}})};
const downloads={async save({filename,data}){const f=new File([data],filename,{type:data?.type||'application/octet-stream'});if(navigator.canShare?.({files:[f]})&&/iP(ad|hone)|Macintosh/.test(navigator.userAgent)&&navigator.maxTouchPoints>1)try{return await navigator.share({files:[f]})}catch(e){if(e?.name==='AbortError')throw{code:'declined'}}const a=document.createElement('a'),u=URL.createObjectURL(f);a.href=u;a.download=filename;a.click();setTimeout(()=>URL.revokeObjectURL(u),60000)}};
const S={db,downloads,user:{id:async()=>'local'}};window.claude={use:async n=>S[n]||null};
/* funcionamiento sin conexión */
const E=window.ORION_SIN={estado:'',oye:()=>{}},di=t=>{E.estado=t;E.oye(t)};
if('serviceWorker'in navigator&&/^https?:$/.test(location.protocol)){const ya=!!navigator.serviceWorker.controller;navigator.serviceWorker.addEventListener('message',e=>{if(e.data?.orion==='copia')di(e.data.falta?'Preparando el uso sin conexión, '+(e.data.total-e.data.falta)+' de '+e.data.total:e.data.error?'Copia sin conexión incompleta. Se reanuda al abrir ORION con internet.':'Disponible sin conexión.')});
 navigator.serviceWorker.register('sw.js').then(()=>navigator.serviceWorker.ready).then(r=>{r.active.postMessage('copia');if(!ya&&!window.crossOriginIsolated)navigator.serviceWorker.addEventListener('controllerchange',()=>{if(!sessionStorage.getItem('orion-aislada')){sessionStorage.setItem('orion-aislada','1');location.reload()}},{once:true})}).catch(()=>di('Este navegador no permite el uso sin conexión.'))}
/* la normativa se comprueba una vez al día, al abrir con conexión */
addEventListener('load',()=>{const N=window.ORION_NORMA;N.pon(new URL('biblioteca/',document.baseURI).href);setTimeout(async()=>{try{await N.prepara();const u=+(await N.dato('mirado'))||0;if(navigator.onLine&&(Date.now()-u>72e6||!N.info().n))await N.actualiza()}catch{}},6000)});
})();
