/* Memoria común: qué se comparte y cómo se unen los cambios. Sin pantalla ni red, para usarlo igual en la app, en segundo plano y en el PC */
(g=>{
const B='data/users/local/',CLAVE=/^data\/users\/local\/(prefs|relevo|lists\/(items|memory|things)\/[\w-]{1,80})$/,PROPIAS=['giro','hablar','movil','atajos'];
const canon=v=>v===null||typeof v!=='object'?JSON.stringify(v??null):Array.isArray(v)?'['+v.map(canon).join()+']':'{'+Object.keys(v).filter(k=>v[k]!==undefined).sort().map(k=>JSON.stringify(k)+':'+canon(v[k])).join()+'}';
const huella=v=>{const s=canon(v);let a=0xdeadbeef,b=0x41c6ce57;for(let i=0;i<s.length;i++){const c=s.charCodeAt(i);a=Math.imul(a^c,2654435761);b=Math.imul(b^c,1597334677)}a=Math.imul(a^a>>>16,2246822507)^Math.imul(b^b>>>13,3266489909);b=Math.imul(b^b>>>16,2246822507)^Math.imul(a^a>>>13,3266489909);return(4294967296*(2097151&b)+(a>>>0)).toString(36)};
const linea=x=>x.h+'|'+String(x.u).slice(0,120),esDiario=v=>v?.kind==='diario'&&Array.isArray(v.l);
/* qué puede salir de este equipo */
const permite=(k,v,trabajo,esT)=>{if(!CLAVE.test(k))return null;if(v===null)return v;
 if(k.includes('/things/')){if(v.kind==='saber'||/\/(red|ult-[\w-]*)$/.test(k))return null;if(esDiario(v)){if(trabajo)return v;const l=v.l.filter(x=>!x.w&&!esT(x.u));return l.length?{...v,l}:null}if(!trabajo&&esT((v.title||'')+' '+(v.text||'').slice(0,2000)))return null}
 if(!trabajo&&k.includes('/memory/')&&(v.cat==='Proyectos y trabajo'||esT(v.text||'')))return null;
 if(!trabajo&&k.includes('/items/')&&esT(v.text||''))return null;
 return canon(v).length>4e5?null:v};
/* M: por cada dato, cuándo cambió por última vez y su huella */
const repasa=(D,M,t0)=>{let n=0;for(const k in D){if(!CLAVE.test(k))continue;const h=huella(D[k]),m=M[k];if(m&&!m.x&&m.h===h)continue;M[k]={t:m?Math.max(Date.now(),m.t+1):t0??Date.now(),h,...(m?.b?{b:m.b}:{})};n++}for(const k in M)if(!(k in D)&&!M[k].x){M[k]={t:Math.max(Date.now(),M[k].t+1),x:1};n++}return n};
const saca=(D,M,trabajo,esT)=>{const e={};for(const k in M){const m=M[k];if(m.x){e[k]={t:m.t,x:1};continue}const v=permite(k,D[k],trabajo,esT);if(v)e[k]={t:m.t,v,...(m.b?{b:m.b}:{})}}return e};
const mezcla=(D,M,R)=>{const C=[];for(const k in R){if(!CLAVE.test(k))continue;const r=R[k],m=M[k],aqui=D[k];if(!r||!Number.isFinite(r.t)||r.t>Date.now()+864e5)continue;
  if(r.x){if(!m||r.t>m.t){M[k]={t:r.t,x:1};if(aqui!==undefined)C.push([k,null])}continue}
  if(!r.v||typeof r.v!=='object')continue;
  if(esDiario(r.v)&&!(m?.x&&m.t>=r.t)){const b=[...new Set([...(m?.b||[]),...(Array.isArray(r.b)?r.b:[])])].slice(-300),S=new Map;for(const x of[...(esDiario(aqui)?aqui.l:[]),...r.v.l])if(x&&typeof x.u==='string'&&!b.includes(linea(x))&&!S.has(linea(x)))S.set(linea(x),x);
   const l=[...S.values()].map((x,i)=>[x,i]).sort((p,q)=>p[0].h<q[0].h?-1:p[0].h>q[0].h?1:p[1]-q[1]).map(p=>p[0]).slice(-150),v={...r.v,...(aqui||{}),l,at:Math.max(aqui?.at||0,r.v.at||0)};
   if(!aqui||canon(v)!==canon(aqui))C.push([k,v]);M[k]={t:Math.max(m?.t||0,r.t),h:huella(v),...(b.length?{b}:{})};continue}
  if(m&&r.t<=m.t)continue;
  let v=r.v;if(k===B+'prefs'&&aqui){v={...v};for(const p of PROPIAS)if(p in aqui)v[p]=aqui[p];else delete v[p]}
  M[k]={t:r.t,h:huella(v)};if(aqui===undefined||canon(aqui)!==canon(v))C.push([k,v])}return C};
/* al borrar una línea de una conversación se apunta cuál, para que no vuelva desde otro equipo */
const borradas=(antes,ahora,M,k)=>{if(!esDiario(antes)||!esDiario(ahora)||ahora.l.length>=antes.l.length)return;const S=new Set(ahora.l.map(linea));(M[k]??={t:0,h:''}).b=[...(M[k].b||[]),...antes.l.map(linea).filter(x=>!S.has(x))].slice(-300)};
/* recibir con la página cerrada: datos y marcas en JSON, y los textos de los demás equipos */
const fondo=(d,m,L)=>{const D=JSON.parse(d),M=JSON.parse(m),C=new Map;repasa(D,M);for(const t of L){let o;try{o=JSON.parse(t)}catch{continue}if(o?.v!==1||!o.e)continue;for(const[k,v]of mezcla(D,M,o.e)){C.set(k,v);if(v===null)delete D[k];else D[k]=v}}return JSON.stringify({cambios:[...C].map(([k,v])=>({k,v:v===null?null:JSON.stringify(v)})),marcas:M})};
g.ORION_MOTOR={B,canon,huella,linea,esDiario,repasa,saca,mezcla,borradas,fondo};
})(globalThis);
