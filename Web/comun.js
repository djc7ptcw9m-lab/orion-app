/* Memoria común: un mismo ORION en varios equipos. Aquí se decide qué se comparte y cómo se une; el cifrado y los archivos van aparte */
(()=>{
const O=window.ORION_APP,B='data/users/local/',CLAVE=/^data\/users\/local\/(prefs|relevo|lists\/(items|memory|things)\/[\w-]{1,80})$/,PROPIAS=['giro','hablar','movil','atajos'];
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
O.motor={canon,huella,repasa,saca,mezcla,borradas};

const N=(que,d={})=>window.webkit.messageHandlers.orion.postMessage({a:'nube',que,...d}),falla=e=>String(e?.message||e||'').split('|').pop()||'No se ha podido hacer.';
let E={},M=null,sucio=true,visto={},ultimo='',ocupado=false,mal='',alDia=0;const esT=t=>!!O.esTrabajo?.(String(t||''));
const marcas=async()=>{if(!M){const s=(await O.datos.todo())[B+'marcas'];M=s?.m||{}}return M};
const guardaM=()=>O.datos.pon([[B+'marcas',{m:M}]]);
O.cambio=(k,antes,ahora)=>{sucio=true;if(M&&E.id)borradas(antes,ahora,M,k);if(E.id&&esDiario(ahora)&&(!esDiario(antes)||ahora.l.length>antes.l.length)){const x=ahora.l.at(-1);relevo({u:x.w||esT(x.u)?'':x.u.slice(0,160)})}clearTimeout(O.prisa);if(E.id)O.prisa=setTimeout(ciclo,1200)};
O.sucio=()=>{sucio=true};

/* relevo: lo último que se hacía, para seguir en otro equipo */
let rl={},rt=0;const relevo=o=>{rl={...rl,...o};clearTimeout(rt);rt=setTimeout(async()=>{const D=await O.datos.todo(),v={equipo:E.equipo,nombre:E.nombre,at:Date.now(),q:rl.q||'',u:rl.u||''};if(canon({...v,at:0})===canon({...(D[B+'relevo']||{}),at:0}))return;await O.datos.pon([[B+'relevo',v]]);sucio=true;ciclo()},900)};
const propone=v=>{if(!v||v.equipo===E.equipo||Date.now()-v.at>432e5)return;let u=0;try{u=+localStorage.getItem('orion-relevo')||0}catch{}if(v.at<=u)return;const q=document.getElementById('q');if(q.value||O.enUso?.())return;try{localStorage.setItem('orion-relevo',v.at)}catch{}
 const d='En '+(v.nombre||'otro equipo');if(v.q)O.propone?.(d+' quedó a medias: «'+v.q.slice(0,90)+'»','Continuar',()=>{q.value=v.q;rl.q=v.q;q.focus()});else if(v.u)O.propone?.(d+' hablábamos de: «'+v.u.slice(0,90)+'»','Continuar',()=>O.sigue?.())};
addEventListener('DOMContentLoaded',()=>{const q=document.getElementById('q'),f=()=>{if(E.id)relevo({q:esT(q.value)?'':q.value.slice(0,4000)})};q.addEventListener('input',f);document.getElementById('ask').addEventListener('submit',()=>setTimeout(f,50))});

async function aplica(R){const C=await O.datos.pon(D=>mezcla(D,M,R));if(!C.length)return 0;const p=C.find(c=>c[0]===B+'prefs');if(p?.[1])O.alPrefs?.(p[1]);if(C.some(c=>esDiario(c[1])))O.alHilo?.();const r=C.find(c=>c[0]===B+'relevo');if(r)setTimeout(()=>propone(r[1]),900);return C.length}
async function ciclo(){if(ocupado||!E.id)return;ocupado=true;try{await marcas();const D=await O.datos.todo();let toca=false;if(sucio){sucio=false;toca=repasa(D,M)>0}
  if(E.carpeta){const L=JSON.parse(await N('lee',{visto}));for(const x of L){try{const o=JSON.parse(x.texto);if(o.v===1&&o.e)toca=await aplica(o.e)>0||toca}catch{}visto[x.nombre]=x.sello}
   const t=JSON.stringify({v:1,equipo:E.equipo,nombre:E.nombre,e:saca(await O.datos.todo(),M,E.trabajo,esT)}),h=huella(t);if(h!==ultimo){await N('escribe',{texto:t});ultimo=h}mal='';alDia=Date.now()}
  if(toca)await guardaM()}catch(e){mal=falla(e);sucio=true}finally{ocupado=false;linea_()}}
O.sincroniza=()=>ciclo();
setInterval(()=>{if(!document.hidden)ciclo()},5000);
const lee=async()=>{E=JSON.parse(await N('estado'));return E};
/* al crear, manda lo de aquí; al unirse, manda lo que ya había en la memoria */
const estrena=async nuevo=>{M={};visto={};ultimo='';repasa(await O.datos.todo(),M,nuevo?Date.now():1);await guardaM();sucio=true};

/* pantalla */
const H=(t,a={},...k)=>{const e=document.createElement(t);for(const x in a)x==='text'?e.textContent=a[x]:x==='on'?e.onclick=a[x]:e.setAttribute(x,a[x]);e.append(...k);return e};
const dialogo=(t,x,...k)=>{const di=H('p',{class:'nota',role:'status'}),fila=H('div',{class:'row'}),d=H('dialog',{},H('h2',{text:t}),H('p',{class:'nota',text:x}),...k,di,fila);d.di=m=>{di.textContent=m};d.pie=(...b)=>fila.replaceChildren(...b);d.onclose=()=>{d.remove();d.fin?.()};document.body.append(d);d.showModal();return d};
const bot=(t,f)=>H('button',{type:'button',text:t,on:f}),grande=t=>H('p',{text:t,style:'font-size:30px;letter-spacing:.08em;margin:14px 0;overflow-wrap:anywhere;-webkit-user-select:text;user-select:text'});
let sitio=null;const linea_=()=>{const e=document.getElementById('com-e');if(e)e.textContent=mal?'No se ha podido actualizar: '+mal:!E.carpeta?'Falta elegir la carpeta de iCloud Drive para mantenerse al día fuera de esta wifi.':alDia?'Al día, comprobado a las '+new Date(alDia).toLocaleTimeString('es-ES',{hour:'2-digit',minute:'2-digit',second:'2-digit'})+'.':'Comprobando…'};
const enseña=(c,t='Código de recuperación')=>{const d=dialogo(t,'Sirve para unir un equipo nuevo cuando no tengas otro cerca. Quien lo tenga, y además tenga acceso a tu carpeta, puede leer la memoria. Guárdalo en la app Contraseñas; ORION no puede recuperarlo por ti.',grande(c));d.pie(bot('Copiar',()=>N('copia',{texto:c}).then(()=>d.di('Copiado durante dos minutos.'))),bot('Guardado',()=>d.close()));return d};
const carpeta=async()=>{try{if(await N('carpeta')){await lee();visto={};ultimo='';sucio=true;ciclo()}}catch(e){alert_(falla(e))}O.pintaComun()};
const alert_=m=>{const d=dialogo('Memoria común',m);d.pie(bot('Cerrar',()=>d.close()))};
async function empieza(){try{const c=await N('crea');await lee();await estrena(true);const d=enseña(c);d.fin=()=>{O.pintaComun();if(!E.carpeta)carpeta()}}catch(e){alert_(falla(e))}}
function conCodigo(){const i=H('input',{autocapitalize:'characters',autocomplete:'off',spellcheck:'false','aria-label':'Código de recuperación',placeholder:'XXXXX-XXXXX-XXXXX-XXXXX-XXXXX'}),d=dialogo('Unir con el código de recuperación','Escribe el código y elige la misma carpeta de iCloud Drive que usan tus otros equipos.',i);
 d.pie(bot('Cancelar',()=>d.close()),bot('Unir',async()=>{d.di('Buscando tu memoria…');try{await N('une',{codigo:i.value});await lee();await estrena(false);await ciclo();d.close();O.pintaComun()}catch(e){d.di(falla(e))}}));i.focus()}
let vinculo=null;O.vinculo=v=>vinculo?.(v);
async function ofrece(){const n=grande('······'),d=dialogo('Vincular otro equipo','En el otro equipo, abre ORION en Administrar, Memoria común, y pulsa «Unir por wifi». Los dos deben estar en la misma wifi.',n);d.fin=()=>{vinculo=null;N('cancela').catch(()=>{})};const b=bot('Enviar memoria',async()=>{b.disabled=true;d.di('Enviando…');try{await N('confirma')}catch(e){d.di(falla(e))}});b.disabled=true;d.pie(bot('Cancelar',()=>d.close()),b);
 vinculo=([f,x])=>{if(f==='codigo'){n.textContent=x.slice(0,3)+' '+x.slice(3);d.di('Escribe este código en el otro equipo.')}else if(f==='coincide'){d.di('Si el otro equipo dice que el código coincide, pulsa «Enviar memoria». Si no, cancela.');b.disabled=false}else if(f==='hecho'){d.di('Hecho. Ya son el mismo ORION.');d.pie(bot('Cerrar',()=>d.close()))}else if(f==='error'){d.di(x);b.disabled=true}};
 try{await marcas();repasa(await O.datos.todo(),M);await guardaM();await N('ofrece',{texto:JSON.stringify({v:1,equipo:E.equipo,nombre:E.nombre,e:saca(await O.datos.todo(),M,E.trabajo,esT)})});d.di('Esperando al otro equipo…')}catch(e){d.di(falla(e))}}
async function busca(){const i=H('input',{inputmode:'numeric',maxlength:7,autocomplete:'off','aria-label':'Código de seis cifras',placeholder:'000 000',style:'font-size:26px;letter-spacing:.1em'}),d=dialogo('Unir por wifi','En tu otro ORION, pulsa «Vincular otro equipo». Aparecerá allí un código de seis cifras.',i);i.disabled=true;d.fin=()=>{vinculo=null;N('cancela').catch(()=>{})};
 const b=bot('Comprobar',async()=>{try{await N('comprueba',{codigo:i.value});i.disabled=b.disabled=true;d.di('El código coincide. Ahora pulsa «Enviar memoria» en el otro equipo.')}catch(e){d.di(falla(e))}});b.disabled=true;d.pie(bot('Cancelar',()=>d.close()),b);d.di('Buscando…');
 vinculo=async([f,x])=>{if(f==='listo'){i.disabled=b.disabled=false;i.focus();d.di('Encontrado. Escribe el código que ves en el otro equipo.')}else if(f==='recibido'){d.di('Recibiendo la memoria…');try{await lee();await estrena(false);const o=JSON.parse(x);await aplica(o.e);await guardaM();sucio=true;d.di('Hecho. Ya son el mismo ORION. Falta elegir la carpeta de iCloud Drive para mantenerse al día.');d.pie(bot('Más tarde',()=>d.close()),bot('Elegir carpeta',()=>{d.close();carpeta()}));O.pintaComun()}catch(e){d.di(falla(e))}}else if(f==='error'){d.di(x);i.disabled=b.disabled=true}};
 try{await N('busca')}catch(e){d.di(falla(e))}}
O.pintaComun=async x=>{sitio=x||sitio;if(!sitio)return;try{await lee()}catch(e){sitio.replaceChildren(H('p',{class:'nota',text:falla(e)}));return}
 const P=t=>H('p',{class:'nota',text:t}),b=(t,f)=>H('button',{type:'button',class:'mas',text:t,on:f});
 if(!E.id)return sitio.replaceChildren(P('Une tus equipos para que sean un mismo ORION: recuerdos, conversaciones, avisos y listas, y lo que quede a medias. Va cifrado, en una carpeta de tu iCloud Drive.'),b('Empezar en este equipo',empieza),b('Unir por wifi con otro ORION',busca),b('Unir con el código de recuperación',conCodigo));
 const t=H('button',{type:'button',class:'mas',role:'switch','aria-checked':String(!!E.trabajo),text:(E.trabajo?'Dejar de compartir':'Compartir también')+' lo del trabajo',on:async()=>{await N('trabajo',{v:!E.trabajo});await lee();ultimo='';ciclo();O.pintaComun()}});
 sitio.replaceChildren(H('p',{text:'Este equipo está unido como '+E.nombre+'.'}),H('p',{class:'nota',id:'com-e'}),b(E.carpeta?'Cambiar la carpeta':'Elegir la carpeta de iCloud Drive',carpeta),b('Vincular otro equipo',ofrece),b('Ver el código de recuperación',()=>N('codigo').then(c=>enseña(c),e=>alert_(falla(e)))),b('Actualizar ahora',()=>{visto={};ciclo()}),t,b('Separar este equipo',()=>{const d=dialogo('Separar este equipo','Conserva lo que ya sabe, pero deja de compartirlo y de recibir novedades.');d.pie(bot('Cancelar',()=>d.close()),bot('Separar',async()=>{await N('olvida');M={};await guardaM();await lee();d.close();O.pintaComun()}))}),
  P(E.trabajo?'Lo del trabajo también se comparte, cifrado, en tu iCloud Drive.':'Lo que reconozco como trabajo se queda en este equipo. Puedo no reconocerlo siempre: revisa lo que sea delicado.'),P('Los documentos añadidos a la red neuronal no se comparten.'));linea_()};
addEventListener('DOMContentLoaded',()=>setTimeout(()=>lee().then(async()=>{if(!E.id)return;await ciclo();const D=await O.datos.todo();propone(D[B+'relevo'])}).catch(()=>{}),1500));
})();
