/* Memoria común: un mismo ORION en varios equipos. Aquí se decide qué se comparte y cómo se une; el cifrado y los archivos van aparte */
(()=>{
const O=window.ORION_APP,{B,canon,huella,esDiario,repasa,saca,mezcla,borradas}=window.ORION_MOTOR;

/* la página de la pantalla externa no sincroniza: queda a la espera */
const N=(que,d={})=>window.ORION_EXTERNA?new Promise(()=>{}):window.webkit.messageHandlers.orion.postMessage({a:'nube',que,...d}),falla=e=>String(e?.message||e||'').split('|').pop()||'No se ha podido hacer.';
let E={},M=null,sucio=true,visto={},ultimo='',ocupado=false,mal='',alDia=0;const esT=t=>!!O.esTrabajo?.(String(t||''));
const marcas=async()=>{if(!M){const s=(await O.datos.todo())[B+'marcas'];M=s?.m||{}}return M};
const guardaM=()=>O.datos.pon([[B+'marcas',{m:M}]]);
O.cambio=(k,antes,ahora)=>{sucio=true;if(M&&E.id)borradas(antes,ahora,M,k);if(E.id&&esDiario(ahora)&&(!esDiario(antes)||ahora.l.length>antes.l.length)){const x=ahora.l.at(-1);relevo({u:x.w||esT(x.u)?'':x.u.slice(0,160)})}clearTimeout(O.prisa);if(E.id)O.prisa=setTimeout(ciclo,1200)};
let relee=false;O.sucio=()=>{sucio=relee=true};

/* relevo: lo último que se hacía, para seguir en otro equipo */
let rl={},rt=0;const relevo=o=>{rl={...rl,...o};clearTimeout(rt);rt=setTimeout(async()=>{const D=await O.datos.todo(),v={equipo:E.equipo,nombre:E.nombre,at:Date.now(),q:rl.q||'',u:rl.u||''};if(canon({...v,at:0})===canon({...(D[B+'relevo']||{}),at:0}))return;await O.datos.pon([[B+'relevo',v]]);sucio=true;ciclo()},900)};
const propone=v=>{if(!v||v.equipo===E.equipo||Date.now()-v.at>432e5)return;let u=0;try{u=+localStorage.getItem('orion-relevo')||0}catch{}if(v.at<=u)return;const q=document.getElementById('q');if(q.value||O.enUso?.())return;try{localStorage.setItem('orion-relevo',v.at)}catch{}
 const d='En '+(v.nombre||'otro equipo');if(v.q)O.propone?.(d+' quedó a medias: «'+v.q.slice(0,90)+'»','Continuar',()=>{q.value=v.q;rl.q=v.q;q.focus()});else if(v.u)O.propone?.(d+' hablábamos de: «'+v.u.slice(0,90)+'»','Continuar',()=>O.sigue?.())};
addEventListener('DOMContentLoaded',()=>{const q=document.getElementById('q'),f=()=>{if(E.id)relevo({q:esT(q.value)?'':q.value.slice(0,4000)})};q.addEventListener('input',f);document.getElementById('ask').addEventListener('submit',()=>setTimeout(f,50))});

async function aplica(R){const C=await O.datos.pon(D=>mezcla(D,M,R));if(!C.length)return 0;const p=C.find(c=>c[0]===B+'prefs');if(p?.[1])O.alPrefs?.(p[1]);if(C.some(c=>esDiario(c[1])))O.alHilo?.();const r=C.find(c=>c[0]===B+'relevo');if(r)setTimeout(()=>propone(r[1]),900);return C.length}
async function ciclo(){if(ocupado||!E.id)return;ocupado=true;try{if(relee){relee=false;M=null}await marcas();const D=await O.datos.todo();let toca=false;if(sucio){sucio=false;toca=repasa(D,M)>0}
  if(E.carpeta){const L=JSON.parse(await N('lee',{visto}));for(const x of L){try{const o=JSON.parse(x.texto);if(o.v===1&&o.e)toca=await aplica(o.e)>0||toca}catch{}visto[x.nombre]=x.sello}
   const t=JSON.stringify({v:1,equipo:E.equipo,nombre:E.nombre,e:saca(await O.datos.todo(),M,E.trabajo,esT)}),h=huella(t);if(h!==ultimo){await N('escribe',{texto:t});ultimo=h}mal='';alDia=Date.now()}
  if(toca)await guardaM()}catch(e){mal=falla(e);sucio=true}finally{ocupado=false;linea_()}}
O.sincroniza=()=>ciclo();
setInterval(()=>{if(!document.hidden)ciclo()},5000);
const lee=async()=>{E=JSON.parse(await N('estado'));O.equipo=E.equipo;return E};
/* al crear, manda lo de aquí; al unirse, manda lo que ya había en la memoria */
const estrena=async nuevo=>{M={};visto={};ultimo='';repasa(await O.datos.todo(),M,nuevo?Date.now():1);await guardaM();sucio=true};

/* pantalla */
const H=(t,a={},...k)=>{const e=document.createElement(t);for(const x in a)x==='text'?e.textContent=a[x]:x==='on'?e.onclick=a[x]:e.setAttribute(x,a[x]);e.append(...k);return e};
const dialogo=(t,x,...k)=>{const di=H('p',{class:'nota',role:'status'}),fila=H('div',{class:'row'}),d=H('dialog',{},H('h2',{text:t}),H('p',{class:'nota',text:x}),...k,di,fila);d.di=m=>{di.textContent=m};d.pie=(...b)=>fila.replaceChildren(...b);d.onclose=()=>{d.remove();d.fin?.()};document.body.append(d);d.showModal();return d};
const bot=(t,f)=>H('button',{type:'button',text:t,on:f}),grande=t=>H('p',{text:t,style:'font-size:30px;letter-spacing:.08em;margin:14px 0;overflow-wrap:anywhere;-webkit-user-select:text;user-select:text'});
O.estadoMemoria=()=>!E.id?'Sin configurar':!E.carpeta?'Sin directorio de iCloud Drive':mal?'Error de sincronización':alDia?'Sincronizada a las '+new Date(alDia).toLocaleTimeString('es-ES'):'Sincronización pendiente';
let sitio=null;const linea_=()=>{const e=document.getElementById('com-e');if(e)e.textContent=mal?'Error de sincronización. '+mal:!E.carpeta?'Sincronización inactiva. Requiere seleccionar un directorio de iCloud Drive.':alDia?'Última comprobación a las '+new Date(alDia).toLocaleTimeString('es-ES',{hour:'2-digit',minute:'2-digit',second:'2-digit'})+'.':'Comprobando…'};
const enseña=(c,t='Código de recuperación')=>{const d=dialogo(t,'Permite vincular un equipo nuevo sin otro dispositivo cercano. Junto con el acceso al directorio de iCloud Drive permite descifrar la memoria. Debe conservarse en la app Contraseñas, ya que ORION no puede recuperarlo.',grande(c));d.pie(bot('Copiar',()=>N('copia',{texto:c}).then(()=>d.di('Copiado durante dos minutos.'))),bot('Guardado',()=>d.close()));return d};
const carpeta=async()=>{try{if(await N('carpeta')){await lee();visto={};ultimo='';sucio=true;ciclo()}}catch(e){alert_(falla(e))}O.pintaComun()};
const alert_=m=>{const d=dialogo('Memoria común',m);d.pie(bot('Cerrar',()=>d.close()))};
async function empieza(){try{const c=await N('crea');await lee();await estrena(true);const d=enseña(c);d.fin=()=>{O.pintaComun();if(!E.carpeta)carpeta()}}catch(e){alert_(falla(e))}}
function conCodigo(){const i=H('input',{autocapitalize:'characters',autocomplete:'off',spellcheck:'false','aria-label':'Código de recuperación',placeholder:'XXXXX-XXXXX-XXXXX-XXXXX-XXXXX'}),d=dialogo('Vincular con código de recuperación','Requiere el código de 25 caracteres y el mismo directorio de iCloud Drive que los demás equipos.',i);
 d.pie(bot('Cancelar',()=>d.close()),bot('Vincular',async()=>{d.di('Buscando la memoria común…');try{await N('une',{codigo:i.value});await lee();await estrena(false);await ciclo();d.close();O.pintaComun()}catch(e){d.di(falla(e))}}));i.focus()}
let vinculo=null;O.vinculo=v=>vinculo?.(v);
async function ofrece(){const n=grande('······'),d=dialogo('Vincular otro dispositivo','En el otro dispositivo, abre Administrar, Dispositivos y pulsa «Vincular por red local». Ambos deben estar en la misma red wifi.',n);d.fin=()=>{vinculo=null;N('cancela').catch(()=>{})};const b=bot('Enviar memoria',async()=>{b.disabled=true;d.di('Enviando…');try{await N('confirma')}catch(e){d.di(falla(e))}});b.disabled=true;d.pie(bot('Cancelar',()=>d.close()),b);
 vinculo=([f,x])=>{if(f==='codigo'){n.textContent=x.slice(0,3)+' '+x.slice(3);d.di('Introduce este código en el otro dispositivo.')}else if(f==='coincide'){d.di('Código verificado. Pulsa «Enviar memoria» solo si el otro dispositivo confirma la coincidencia.');b.disabled=false}else if(f==='hecho'){d.di('Vinculación completada.');d.pie(bot('Cerrar',()=>d.close()))}else if(f==='error'){d.di(x);b.disabled=true}};
 try{await marcas();repasa(await O.datos.todo(),M);await guardaM();await N('ofrece',{texto:JSON.stringify({v:1,equipo:E.equipo,nombre:E.nombre,e:saca(await O.datos.todo(),M,E.trabajo,esT)})});d.di('Esperando al otro dispositivo…')}catch(e){d.di(falla(e))}}
async function busca(){const i=H('input',{inputmode:'numeric',maxlength:7,autocomplete:'off','aria-label':'Código de seis cifras',placeholder:'000 000',style:'font-size:26px;letter-spacing:.1em'}),d=dialogo('Vincular por red local','En el dispositivo ya configurado, pulsa «Vincular otro dispositivo». Se mostrará un código de seis cifras.',i);i.disabled=true;d.fin=()=>{vinculo=null;N('cancela').catch(()=>{})};
 const b=bot('Comprobar',async()=>{try{await N('comprueba',{codigo:i.value});i.disabled=b.disabled=true;d.di('Código correcto. Pulsa «Enviar memoria» en el otro dispositivo.')}catch(e){d.di(falla(e))}});b.disabled=true;d.pie(bot('Cancelar',()=>d.close()),b);d.di('Buscando…');
 vinculo=async([f,x])=>{if(f==='listo'){i.disabled=b.disabled=false;i.focus();d.di('Dispositivo localizado. Introduce el código que muestra.')}else if(f==='recibido'){d.di('Recibiendo la memoria…');try{await lee();await estrena(false);const o=JSON.parse(x);await aplica(o.e);await guardaM();sucio=true;d.di('Vinculación completada. La sincronización continua requiere seleccionar un directorio de iCloud Drive.');d.pie(bot('Más tarde',()=>d.close()),bot('Seleccionar directorio',()=>{d.close();carpeta()}));O.pintaComun()}catch(e){d.di(falla(e))}}else if(f==='error'){d.di(x);i.disabled=b.disabled=true}};
 try{await N('busca')}catch(e){d.di(falla(e))}}
O.pintaComun=async x=>{sitio=x||sitio;if(!sitio)return;try{await lee()}catch(e){sitio.replaceChildren(H('p',{class:'nota',text:falla(e)}));return}
 const P=t=>H('p',{class:'nota',text:t}),b=(t,f)=>H('button',{type:'button',class:'mas',text:t,on:f});
 if(!E.id)return sitio.replaceChildren(P('Sincronización cifrada de recuerdos, conversaciones, avisos, listas y contexto en curso a través de iCloud Drive.'),b('Crear el almacén de sincronización',empieza),b('Vincular por red local',busca),b('Vincular con código de recuperación',conCodigo));
 const t=H('button',{type:'button',class:'mas',role:'switch','aria-checked':String(!!E.trabajo),text:(E.trabajo?'Excluir':'Incluir')+' el contenido profesional',on:async()=>{await N('trabajo',{v:!E.trabajo});await lee();ultimo='';ciclo();O.pintaComun()}});
 sitio.replaceChildren(H('p',{text:'Dispositivo vinculado como '+E.nombre+'.'}),H('p',{class:'nota',id:'com-e'}),b(E.carpeta?'Cambiar el directorio':'Seleccionar el directorio de iCloud Drive',carpeta),b('Vincular otro dispositivo',ofrece),b('Mostrar el código de recuperación',()=>N('codigo').then(c=>enseña(c),e=>alert_(falla(e)))),b('Sincronizar ahora',()=>{visto={};ciclo()}),t,b('Desvincular este dispositivo',()=>{const d=dialogo('Desvincular este dispositivo','Los datos almacenados se conservan. Se detienen el envío y la recepción de cambios.');d.pie(bot('Cancelar',()=>d.close()),bot('Desvincular',async()=>{await N('olvida');M={};await guardaM();await lee();d.close();O.pintaComun()}))}),
  P(E.trabajo?'El contenido profesional se sincroniza cifrado.':'El contenido profesional permanece en este dispositivo. La clasificación es automática y admite errores.'),P('Los documentos indexados no se sincronizan.'));linea_()};
lee().catch(()=>{});
addEventListener('DOMContentLoaded',()=>setTimeout(()=>lee().then(async()=>{if(!E.id)return;await ciclo();const D=await O.datos.todo();propone(D[B+'relevo'])}).catch(()=>{}),1500));
})();
