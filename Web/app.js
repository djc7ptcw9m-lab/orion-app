/* Conecta la página de ORION con el iPad o iPhone: modelo, voz, oído y datos del propio dispositivo */
(()=>{
const N=(a,d={})=>window.webkit.messageHandlers.orion.postMessage({a,...d});
const error=e=>{const m=String(e?.message||e||'');const[c,...r]=m.split('|');return r.length?{code:c,message:r.join('|')}:{code:'dispositivo',message:m}};
if(!crypto.randomUUID)crypto.randomUUID=()=>'10000000-1000-4000-8000-100000000000'.replace(/[018]/g,c=>(+c^crypto.getRandomValues(new Uint8Array(1))[0]&15>>+c/4).toString(16));
try{localStorage.setItem('orion-sinclave','1')}catch{}
const O=window.ORION_APP={nivel:-1,usos:null};
const texto=new Map;let n=0;

/* modelo local */
let cola=Promise.resolve();
const modelo=(instrucciones,pregunta,onText,doc=false)=>{const id=++n,p=cola.then(async()=>{if(onText)texto.set(id,onText);try{return await N('modelo',{id,instrucciones,pregunta,doc})}catch(e){throw error(e)}finally{texto.delete(id)}});cola=p.catch(()=>{});return p};
const corta=(t,m)=>t.length>m?t.slice(0,m)+'…':t;
async function sample(i,o={}){if(o.webSearch)throw{code:'sin_internet',message:'El modelo del dispositivo no busca en internet.'};const M=typeof i==='string'?[{role:'user',content:i}]:i,t=await modelo('Sigue las instrucciones al pie de la letra. Responde en español salvo que se pida otra cosa.',corta(M.map(m=>m.content).join('\n\n'),7000),o.onText&&(t=>o.onText({text:t,delta:t})));if(!t)throw{code:'empty_completion'};return{text:t,truncated:false}}
sample.json=async(i,o)=>{const{text:t}=await sample(i,o),c=t.replace(/```\w*/g,'');for(const[a,b]of[['[',']'],['{','}']].sort((x,y)=>(c.indexOf(x[0])+1||1e9)-(c.indexOf(y[0])+1||1e9))){const x=c.indexOf(a),y=c.lastIndexOf(b);if(x>=0&&y>x)try{return JSON.parse(c.slice(x,y+1))}catch{}}throw{code:'invalid_json',text:t}};
sample.limits=async()=>({maxPromptBytes:7000,tools:null,webSearch:null});

/* datos: un archivo protegido dentro de la app */
let D=null,carga=null;const subs=new Set,copia=x=>x===undefined?x:JSON.parse(JSON.stringify(x)),lee=()=>carga??=N('datos').then(t=>D=JSON.parse(t)),avisa=()=>subs.forEach(f=>f());
let fila=Promise.resolve();const escribe=(k,v)=>{const p=fila.then(async()=>{const antes=D[k];await N('dato',{k,v:v===null?null:JSON.stringify(v)});if(v===null)delete D[k];else D[k]=v;O.cambio?.(k,antes,v);setTimeout(avisa)});fila=p.catch(()=>{});return p};
const db={doc:k=>({async get(){const v=(await lee())[k];return{exists:v!==undefined,data:()=>copia(v),metadata:{fromCache:false}}},async set(v){await lee();await escribe(k,copia(v))},async delete(){await lee();await escribe(k,null)}}),
 collection:c=>({onSnapshot(ok,no){const f=()=>lee().then(d=>ok({docs:Object.keys(d).filter(k=>k.startsWith(c+'/')).map(k=>({data:()=>copia(d[k])}))}),e=>no?.(e));subs.add(f);f();return()=>subs.delete(f)}})};
/* escritura de varios datos a la vez, para la memoria común */
O.datos={todo:async()=>{await fila;return lee()},pon:L=>{const p=fila.then(async()=>{await lee();if(typeof L==='function')L=L(D);if(!L.length)return L;await N('varios',{lista:L.map(([k,v])=>({k,v:v===null?null:JSON.stringify(v)}))});for(const[k,v]of L)if(v===null)delete D[k];else D[k]=v;if(L.some(([k])=>k.includes('/lists/')))setTimeout(avisa);return L});fila=p.catch(()=>{});return p}};
const base64=async d=>{const b=new Uint8Array(await(d instanceof Blob?d:new Blob([d])).arrayBuffer());let s='';for(let i=0;i<b.length;i+=32768)s+=String.fromCharCode(...b.subarray(i,i+32768));return btoa(s)};
const downloads={async save({filename,data}){if(!await N('guarda',{nombre:filename,datos:await base64(data)}))throw{code:'declined'}}};
const S={sample,db,downloads,user:{id:async()=>'local'}};window.claude={use:async k=>S[k]||null};

/* voz */
O.habla=(t,p)=>N('habla',{texto:t,ritmo:+p.rate,tono:+p.tone,robot:+p.robot}).then(()=>{O.nivel=-1},e=>{O.nivel=-1;throw error(e)});
O.calla=()=>{O.nivel=-1;N('calla').catch(()=>{})};
O.identifica=para=>N('identifica',{motivo:para||'cambiar la configuración'}).catch(()=>false);
O.pausa=1.5;O.nombre='Orión';window.orionAbre=async url=>{if(!await N('abre',{url}))throw new Error('No se puede abrir')};

/* oído */
let oido=null;
class Oido{constructor(){this.lang='es-ES';this.continuous=false}
 start(){oido?.abort();oido=this;this.vivo=true;N('oye',{pausa:O.pausa+.4,nombre:O.nombre}).then(()=>{if(!this.vivo)return;this.onstart?.();if(!this.continuous)this.t=setTimeout(()=>this.fin(),9000)},e=>{if(this.vivo){this.cierra();this.onerror?.({error:error(e).code})}})}
 texto(t){if(!this.vivo)return;clearTimeout(this.t);const r=[{transcript:t}];r.isFinal=true;this.onresult?.({results:[r]})}
 fin(){if(!this.vivo)return;this.cierra();this.onend?.()}
 cierra(){this.vivo=false;clearTimeout(this.t);if(oido===this){oido=null;N('sordo').catch(()=>{})}}
 stop(){this.fin()}abort(){this.cierra()}}
window.SpeechRecognition=window.webkitSpeechRecognition=Oido;
/* avisos en todos los equipos, con la app Recordatorios de Apple */
O.pintaAvisos=async c=>{let si=false;try{si=await N('recordatorios',{})}catch{}const p=document.createElement('p'),b=document.createElement('button');p.className='nota';p.textContent=si?'Los avisos con hora se guardan también en Recordatorios de Apple, en la lista ORION, y suenan en todos tus dispositivos aunque ORION esté cerrado en ellos. Lo de trabajo y los temporizadores avisan solo aquí.':'Un aviso creado en este equipo solo suena aquí, o donde abras ORION después. Con Recordatorios de Apple suena en todos tus dispositivos. Apple podrá ver el texto de esos avisos.';b.type='button';b.className='mas';b.textContent=si?'Dejar de usar Recordatorios de Apple':'Avisar en todos mis dispositivos';b.onclick=async()=>{try{await N('recordatorios',{pon:!si});c.replaceChildren();O.pintaAvisos(c)}catch(e){p.textContent=error(e).message}};c.append(p,b)};
window.ORION_EV=(q,v,id)=>{if(q==='texto')texto.get(id)?.(v);else if(q==='nivel')O.nivel=v;else if(q==='oigo')oido?.texto(v);else if(q==='calla')oido?.fin();else if(q==='sinmicro'){const o=oido;if(o){o.cierra();o.onerror?.({error:'audio-capture'})}}else if(q==='datos'){carga=null;O.sucio?.();avisa();O.sincroniza?.()}else if(q==='vinculo')O.vinculo?.(v);else if(q==='informe')O.informe?.()};

/* pantalla: en negro baja el brillo al mínimo; con escucha continua no se bloquea sola */
addEventListener('DOMContentLoaded',()=>{const x=document.getElementById('night'),w=document.getElementById('wake'),f=()=>N('pantalla',{negro:!x.hidden,despierta:!x.hidden||w.getAttribute('aria-pressed')==='true'}).catch(()=>{}),o=new MutationObserver(f);o.observe(x,{attributes:true,attributeFilter:['hidden']});o.observe(w,{attributes:true,attributeFilter:['aria-pressed']})});
/* órdenes sobre la propia app */
O.orden=t=>{const s=llano(t).replace(/[^a-z0-9ñ ]/g,' ').replace(/\s+/g,' ').trim().replace(/^(por favor|oye|orion) /,'').replace(/ por favor$/,'');
 if(/^(apaga(r|me)?|oscurece|pon en negro) (la )?pantalla( en negro)?$|^pantalla (en negro|apagada)$|^(duermete|a dormir|modo noche)$/.test(s))return'negro';
 if(/^(despierta(te)?|enciende(r)? (la )?pantalla|vuelve)$/.test(s))return'despierta';
 const m=s.match(/^(?:abre|abreme|muestra|muestrame|ensename|ver) (?:la |el |los |las |mi |mis |tu |tus )?(red neuronal|red|memoria|recuerdos|avisos|recordatorios|listas|actividad|ajustes|administrar|configuracion)$/);
 return m?{red:'red','red neuronal':'red',memoria:'mem',recuerdos:'mem',avisos:'rem',recordatorios:'rem',listas:'rem',actividad:'act',ajustes:'cfg',administrar:'cfg',configuracion:'cfg'}[m[1]]:''};

/* avisos dichos en español: se resuelven sin ningún modelo */
const llano=s=>s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'');
const NUM={una:1,dos:2,tres:3,cuatro:4,cinco:5,seis:6,siete:7,ocho:8,nueve:9,diez:10,once:11,doce:12},DIAS=['domingo','lunes','martes','miercoles','jueves','viernes','sabado'],MES=['enero','febrero','marzo','abril','mayo','junio','julio','agosto','septiembre','octubre','noviembre','diciembre'];
const ORDEN=/^(?:oye |por favor,? )?(recuerdame|avisame|despiertame|(?:pon|ponme|crea|creame|programa|programame) (?:un |una )?(?:recordatorio|aviso|alarma))\b[\s,:]*/;
O.aviso=(t,ahora=new Date())=>{let o=t.trim().replace(/[.!¡¿?]+$/,'').normalize('NFC'),s=llano(o);if(s.length!==o.length)return null;const m0=s.match(ORDEN);if(!m0)return null;const des=/^(despiertame)|alarma$/.test(m0[1]);
 const quita=m=>{o=o.slice(0,m.index)+' '+o.slice(m.index+m[0].length);s=s.slice(0,m.index)+' '+s.slice(m.index+m[0].length)};quita(m0);
 let d=new Date(ahora),conDia=false,rep=null,m;d.setSeconds(0,0);
 if(m=s.match(/\b(todos los dias|cada dia|a diario)\b/)){rep='diario';quita(m)}else if(m=s.match(/\b(de lunes a viernes|los dias laborables|entre semana)\b/)){rep='laborables';quita(m)}else if(m=s.match(/\b(?:cada|todos los) (domingo|lunes|martes|miercoles|jueves|viernes|sabado)s?\b/)){rep='semanal';const k=(DIAS.indexOf(m[1])-d.getDay()+7)%7;d.setDate(d.getDate()+k);conDia=k>0;quita(m)}
 let hora=null,min=0,parte='';
 if(m=s.match(/\b(?:a|para|sobre) las? (\d{1,2}|una|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez|once|doce)(?:(?:[:.h]| y )(\d{2})\b| (y media|y cuarto|menos cuarto|en punto|y (?:cinco|diez|veinte|veinticinco)|menos (?:cinco|diez|veinte|veinticinco)))?(?: ?(?:de|por) la (manana|tarde|noche|madrugada)\b| ?(am|pm)\b| ?h(?:oras)?\b)?/)){hora=/\d/.test(m[1])?+m[1]:NUM[m[1]];const x=m[3]||'',Q={media:30,cuarto:15,cinco:5,diez:10,veinte:20,veinticinco:25}[x.split(' ')[1]]||0;min=m[2]?+m[2]:x.startsWith('menos')?-Q:Q;parte=m[4]||{am:'manana',pm:'tarde'}[m[5]]||'';quita(m)}
 else if(m=s.match(/\b(?:al|a) (mediodia|medianoche)\b/)){hora=m[1]==='mediodia'?12:24;parte='exacta';quita(m)}
 if(m=s.match(/\bpasado manana\b/)){d.setDate(d.getDate()+2);conDia=true;quita(m)}else if(m=s.match(/\b(?:el dia |el |para el )?(\d{1,2}) de (enero|febrero|marzo|abril|mayo|junio|julio|agosto|septiembre|octubre|noviembre|diciembre)(?: de (\d{4}))?\b/)){const dia=+m[1];d=new Date(m[3]?+m[3]:d.getFullYear(),MES.indexOf(m[2]),dia,d.getHours(),d.getMinutes());if(d.getDate()!==dia)return null;if(!m[3]&&d<new Date(ahora.getFullYear(),ahora.getMonth(),ahora.getDate()))d.setFullYear(d.getFullYear()+1);conDia=true;quita(m)}
 else if(m=s.match(/\b(?:para )?(?:el |este |el proximo )(domingo|lunes|martes|miercoles|jueves|viernes|sabado)\b/)){d.setDate(d.getDate()+((DIAS.indexOf(m[1])-d.getDay()+7)%7||7));conDia=true;quita(m)}
 else if(m=s.match(/\bmanana(?: por la (manana|tarde|noche))?\b/)){d.setDate(d.getDate()+1);conDia=true;parte=parte||m[1]||'';quita(m)}
 else if(m=s.match(/\b(?:hoy|esta (tarde|noche|manana))\b/)){conDia=true;parte=parte||m[1]||'';quita(m)}
 if(hora===null){if(!conDia&&!rep){const x=o.replace(/\s+/g,' ').trim().replace(/^que\s+(?:tengo que\s+)?/,'');return x.length<3||des||/^(qué|cuál|cuáles|cuándo|cómo|dónde|quién|quiénes|cuánt|si )/i.test(x)?null:{texto:x[0].toUpperCase()+x.slice(1),due:null,rep:null}}if(!parte)return{falta:true};hora={manana:9,tarde:17,noche:21,madrugada:3}[parte];parte='exacta'}
 if(hora>24||Math.abs(min)>59)return null;
 if(hora<12&&(parte==='tarde'||parte==='noche'))hora+=12;else if(hora===12&&(parte==='noche'||parte==='madrugada'))hora=24;
 d.setHours(hora,min,0,0);
 /* sin decir mañana o tarde: la próxima vez que el reloj marque esa hora */
 if(!parte&&!des&&hora>0&&hora<12&&(conDia?hora<7:d<=ahora)){const e=new Date(d);e.setHours(e.getHours()+12);if(e>ahora)d=e}
 if(d<=ahora){if(rep)do d.setDate(d.getDate()+(rep==='semanal'?7:1));while(d<=ahora);else if(!conDia)d.setDate(d.getDate()+1);else return{pasado:true}}
 if(rep==='laborables')while(d.getDay()%6===0)d.setDate(d.getDate()+1);
 let x=o.replace(/\s+/g,' ').replace(/\s+([,.;])/g,'$1').trim().replace(/^[\s,]+|[\s,]+$/g,'').replace(/^(?:(?:para|de)\s+)?que\s+(?:tengo que\s+)?/i,'').replace(/^(?:para|de)(?:\s+|$)/i,'').replace(/^del\s+/i,'El ').trim();
 return{texto:x?x[0].toUpperCase()+x.slice(1):des?'Hora de levantarse':'Aviso',due:d.getTime(),rep}};
O.recuerda=t=>{const m=t.trim().match(/^(?:recuerda|apunta|guarda|memoriza|ten en cuenta)\s+que\s+([\s\S]{4,300}?)[.!]*$/i);return m?m[1][0].toUpperCase()+m[1].slice(1):''};

/* Claude: solo si hace falta y está conectado */
const CON='orion-claude';let con=null;O.conectado=()=>{if(con!==null)return con;try{return localStorage.getItem(CON)==='si'}catch{return false}};
/* la conexión se guarda con los datos de la app, no solo en la página */
const EQ='data/users/local/equipo',conecta=v=>{con=v;try{v?localStorage.setItem(CON,'si'):localStorage.removeItem(CON)}catch{}return db.doc(EQ).set({claude:v}).catch(()=>{})};lee().then(d=>{if(con===null&&d[EQ])con=!!d[EQ].claude}).catch(()=>{});
const PIDE=/\b(pregunta(le|selo)?|consulta(lo|le)?|pide(le)?) (esto )?(a|con) claude\b|\busa (a )?claude\b/,
 RED=/\b(busca(me|r)? en (internet|la red|la web)|noticias?|titulares|que tiempo (hace|hara|va a hacer)|va a llover|llovera|llueve|prevision|temperatura (en|de|hace|hara)|cotiza\w*|cartelera|ha quedado (el|la)|resultado (del|de la)|cuanto (cuesta|vale)n?|precio (de|del)|a que hora (abre|cierra|sale|juega|echan)|quien (gano|ha ganado|es el (presidente|alcalde|ministro|entrenador)))\b/,
 INV=/^(por favor |orion )*(investiga|averigua|documentate|informame|que dice)\b|\b(ley( organica)?|real decreto( ley| legislativo)?|decreto|reglamento( ue)?|directiva( ue)?) (numero )?\d+ ?\/ ?\d+/,
 HAZ=/\b(encarga(te)?\b|reserva(me|r)?\b|compra(me|r)? (una|un|unas|unos|dos|entradas|billetes)|gestiona(me)?\b)/;
const aFondo=(t,p)=>'Investiga en fuentes oficiales y responde en español de España, sin formato ni listas. Primer párrafo: la respuesta, en dos o tres frases. Después, en párrafos cortos: lo esencial, con artículos y redacción vigente si es una norma; excepciones, plazos y cambios recientes; y qué no has podido confirmar. No inventes citas. Al final, las direcciones de las fuentes.'+(p.city?' Ciudad de la persona: '+p.city+'.':'')+'\n\n'+t.replace(/^\s*(preg[uú]nta(le|selo)?|cons[uú]lta(lo|le)?|p[ií]de(le)?)\s+(esto\s+)?(a|con)\s+claude\s*[:,]?\s*(que\s+|si\s+)?/i,'');
O.claude=async t=>{try{return await N('claude',{texto:t})}catch(e){throw error(e)}};
const paraClaude=(t,p)=>'Responde en español de España, para leerse en voz alta: sin formato, sin listas y en menos de cinco frases. Busca en internet si el dato puede haber cambiado; si no lo encuentras, dilo.'+(p.city?' Ciudad de la persona: '+p.city+'.':'')+'\n\n'+t.replace(/^\s*(preg[uú]nta(le|selo)?|cons[uú]lta(lo|le)?|p[ií]de(le)?)\s+(esto\s+)?(a|con)\s+claude\s*[:,]?\s*(que\s+|si\s+)?/i,'');
O.conecta=()=>{const E=(t,a={},...k)=>{const e=document.createElement(t);for(const x in a)x==='text'?e.textContent=a[x]:x==='on'?e.onclick=a[x]:e.setAttribute(x,a[x]);e.append(...k);return e},di=E('p',{class:'nota',role:'status'}),d=E('dialog',{},E('h2',{text:'Conectar con Claude'}),E('p',{class:'nota',text:'ORION responde solo, en este dispositivo, y mira por su cuenta las noticias, el tiempo y Wikipedia. Claude hace falta para otras búsquedas en internet y para lo más difícil. Usa tu plan, sin clave ni pago aparte. Apple solo permite hablar con su app a través de Atajos. Con el paso 1 se abre un instante; con el 2, trabaja por detrás.'}),
 E('details',{open:''},E('summary',{text:'1. Conectar'}),E('ol',{},...['Instala Atajos y Claude, y entra en Claude con tu cuenta.','En Atajos, pulsa + y añade «Preguntar a Claude». En su campo, elige «Entrada del atajo».','Despliega esa acción con su flecha y desactiva «Mostrar al ejecutar». Así no pedirá OK.','Llámalo ORION Claude, tal cual, y guárdalo.','Vuelve aquí y pulsa «Probar».'].map(t=>E('li',{text:t,style:'margin:8px 0'})))),
 E('details',{},E('summary',{text:'2. Que no se abra Atajos'}),E('p',{class:'nota',text:'Un segundo atajo espera por detrás mientras usas ORION, y la respuesta llega aquí directamente.'}),E('ol',{},...['En Atajos, ve a Automatización y pulsa +. Elige App, ORION, «Se abre» y «Ejecutar inmediatamente». Desactiva «Notificar al ejecutarse».','Crea una automatización en blanco y añade «Repetir», 300 veces. Todo lo demás va dentro.','Añade «Esperar pregunta de ORION».','Añade «Si»: el resultado es FIN. Dentro, «Detener este atajo».','Añade otro «Si»: el resultado de «Esperar pregunta de ORION» empieza por ORION. Dentro, «Preguntar a Claude» con ese resultado, sin «Mostrar al ejecutar», y «Entregar respuesta a ORION» con lo que responda.','Cierra ORION, vuelve a abrirlo y pulsa «Probar».'].map(t=>E('li',{text:t,style:'margin:8px 0'})))),di,
 E('div',{class:'row'},...(O.conectado()?[E('button',{type:'button',text:'Desconectar',on:()=>{conecta(false);d.close()}})]:[]),E('button',{type:'button',text:'Cerrar',on:()=>d.close()}),E('button',{type:'button',text:'Abrir Atajos',on:()=>N('abre',{url:'shortcuts://'}).then(b=>{if(!b)di.textContent='Atajos no está instalada. Descárgala del App Store.'})}),E('button',{type:'button',text:'Probar',on:async()=>{const calla=await N('silencio').catch(()=>false);di.textContent='Preguntando a Claude'+(calla?' por detrás…':'…');try{const r=await O.claude('ORION. Responde solo con la palabra: listo');await conecta(true);di.textContent='Conectado'+(calla?', sin abrir Atajos':'. Para que no se abra Atajos, sigue el paso 2')+'. Claude dice: '+corta(r,80)}catch(e){di.textContent=e.message||'No ha respondido.'}}})));d.onclose=()=>d.remove();document.body.append(d);d.showModal()};

O.matriz=M=>{const E=(t,a={},...k)=>{const e=document.createElement(t);for(const x in a)x==='text'?e.textContent=a[x]:x==='on'?e.onclick=a[x]:e.setAttribute(x,a[x]);e.append(...k);return e},d=E('dialog',{style:'width:min(980px,calc(100% - 32px))'},E('h2',{text:'Matriz DAFO'}),E('div',{style:'display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,360px),1fr));gap:12px;margin-top:12px'},...M.map(([n,l])=>E('section',{style:'border:1px solid var(--ln);border-radius:4px;padding:14px 16px'},E('h3',{text:n[0]+n.slice(1).toLowerCase(),style:'margin:0 0 6px'}),E('ul',{style:'margin:0;padding-left:18px'},...l.map(t=>E('li',{text:t,style:'margin:6px 0'})))))),E('div',{class:'row'},E('button',{type:'button',text:'Cerrar',on:()=>d.close()})));d.onclose=()=>d.remove();document.body.append(d);d.showModal()};
let hc=[];O.responde=async({informe,t,reg,breve,hilo,doc,previa,di,prefs,onText})=>{if(O.directo){const x=O.directo;O.directo='';return{text:await O.claude('ORION. '+x)}}if(informe){di?.('Reuniendo el informe');const F=window.ORION_FUENTES,[a,b]=await Promise.allSettled([prefs.city?F.tiempo('hoy',prefs.city):Promise.reject(),F.noticias(prefs.temas||'',3)]),x=a.value,y=b.value;return{text:[informe,x?.text,y?.text||(a.status==='rejected'&&b.reason?.code==='sin_internet'?'Sin conexión, no puedo añadir las noticias.':'')].filter(Boolean).join('\n\n'),fuentes:[...(y?.fuentes||[]),...(x?.fuentes||[])],tras:[]}}const s=llano(t),B=[],invest=!doc?.length&&INV.test(s.replace(/^\s*(preg|cons|pide)\S*( esto)? (a|con) claude\s*[:,]?\s*/,'')),pedido=PIDE.test(s),privado=reg==='trabajo'||!!doc?.length;
 const aClaude=async()=>{hc=privado?[]:hc.filter(x=>Date.now()-x.at<9e5).slice(-2);const text=await O.claude('ORION. '+(invest?aFondo:paraClaude)(t,prefs)+(hc.length?'\n\nLo último que te pregunté, por si viene al caso:\n'+hc.map(x=>'- '+corta(x.q,200)+' → '+corta(x.a,400)).join('\n'):''));if(!privado)hc.push({q:t,a:text,at:Date.now()});return{text}},boton=['Preguntar a Claude',()=>O.pregunta?.(t)],conectar=['Conectar con Claude',()=>O.conecta()];
 if(!privado&&HAZ.test(s))return{text:prefs.persona==='tu'?'Eso requiere que Claude navegue por una web. Te lo dejo escrito: toca el botón y pulsa enviar en Claude.':'Eso requiere que Claude navegue por una web. Se lo dejo escrito: toque el botón y pulse enviar en Claude.',tras:[['Encargar a Claude','https://claude.ai/new?q='+encodeURIComponent(t)]]};
 if(!pedido&&!doc?.length){const x=await window.ORION_FUENTES.busca(t,{ciudad:prefs.city,temas:prefs.temas,sabe:breve,conectado:O.conectado(),di});if(x)return x}
 if(pedido||invest||RED.test(s)&&!privado){if(O.conectado())return aClaude();return{text:'Las noticias, el tiempo y Wikipedia los miro yo. Para buscar otra cosa en internet me hace falta Claude, que todavía no está conectado.',tras:[conectar]}}
 if(doc?.length&&!pedido)try{const r=await window.ORION_DOC.responde({S:doc,q:t,previa,di,trato:prefs.persona==='tu'?'tutea':'trata de usted',modelo:(a,b,f)=>modelo(a,b,f,true),onText:onText&&(x=>onText({text:x}))});if(!r.text)throw{code:'empty_completion',message:'El modelo no ha respondido.'};const E=r.partes.length?r.partes:r.base;return{...r,tras:[...(r.matriz?[['Ver la matriz',()=>O.matriz(r.matriz)]]:[]),...(E?[O.conectado()?['Analizar con Claude',()=>O.analiza?.(t,E)]:conectar]:[])]}}catch(e){if(e.code==='sin_modelo')return{text:e.message,tras:[conectar]};throw e}
 let H=[],k=1500;for(const m of[...hilo].reverse()){const x=(m.role==='user'?'Persona: ':'Tú: ')+corta(m.content,400);if((k-=x.length)<0||H.length>5)break;H.unshift(x)}
 const q=(H.length?'Conversación hasta ahora:\n'+H.join('\n')+'\n\n':'')+'Persona: '+corta(t,3500);
 try{const text=await modelo(breve,q,onText&&(x=>onText({text:x})));if(!text)throw{code:'empty_completion',message:'El modelo no ha respondido.'};B.push(O.conectado()?boton:conectar);return{text,tras:t.length>24?B:[]}}
 catch(e){if(e.code==='sin_modelo'&&O.conectado()&&!privado)return aClaude();if(e.code==='sin_modelo')return{text:e.message,tras:[conectar]};if(e.code==='rechazado')return{text:'El modelo del dispositivo prefiere no responder a eso.',tras:[O.conectado()?boton:conectar]};throw e}};
})();
