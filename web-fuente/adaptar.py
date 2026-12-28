"""Adapta la versión web de ORION a la app: mismo diseño, servicios del dispositivo."""
import os,re
A=os.path.dirname(os.path.abspath(__file__))
s=open(A+'/index.html',encoding='utf-8').read()
def r(a,b,n=1):
    global s
    assert s.count(a)==n,(s.count(a),a[:90]); s=s.replace(a,b)
r('<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Saira+Semi+Condensed:wght@200;300;400&display=swap">','<style>'+''.join("@font-face{font-family:'Saira Semi Condensed';font-weight:%d;src:url(letra/%d.woff2)}"%(w,w) for w in(200,300,400))+'</style>\n<script src="app.js"></script><script src="doc.js"></script><script src="fuentes.js"></script><script src="motor.js"></script><script src="comun.js"></script>')
r('<link rel="artifact-thumbnail" href="thumb.png">\n','')
r('content="width=device-width,initial-scale=1"','content="width=device-width,initial-scale=1,viewport-fit=cover"')
# voz del dispositivo
r('function vLoad(){if(vReady)return vReady;','function vLoad(){vOk=true;return vReady??=Promise.resolve();')
r("async function ownSay(t){const me=turn;","async function ownSay(t){used='voz propia';return ORION_APP.habla(t,prefs);const me=turn;")
r("const level=()=>{","const level=()=>{if(ORION_APP.nivel>=0)return ORION_APP.nivel;")
r("const vStop=()=>{","const vStop=()=>{ORION_APP.calla();")
# oido del dispositivo
r("r.continuous=wake&&!iOS","r.continuous=wake;ORION_APP.pausa=+prefs.pausa||1.5;ORION_APP.nombre=nomVoz()")
r("(iOS&&!e.results","(false&&!e.results")
r("if(!iOS)await speak(s)","await speak(s)")
r("2000:iOS?450:250","2000:450")
r("Aquí no hay acceso al micrófono: la app de Claude no lo cede. Abre esta página en Safari, o toca el campo de texto y usa el micrófono del teclado.","No puedo oírte. Activa Micrófono y Reconocimiento de voz para Orión en Ajustes del sistema.")
r("'Copiar enlace',()=>navigator.clipboard?.writeText('https://claude.ai/artifact/TU-ORION').then(()=>hint('Enlace copiado. Pégalo en Safari.'),()=>hint('No se ha podido copiar.'))","'Abrir Ajustes',()=>open('app-settings:')")
# seguridad: Face ID del sistema
r("async function pinGate(para){","async function pinGate(para){return ORION_APP.identifica(para);")
r("{P('n-seg','');B('b-prot'","{P('n-seg','La app pide Face ID, o el código del dispositivo, al abrirse, al volver tras cinco minutos y para entrar en Administrar. Los datos se guardan cifrados por el sistema y solo en este dispositivo.')}else if(0){B('b-prot'")
r("(window.ORION_LOCAL?'Modelo local':'Claude')+(!llave?', sin contraseña'","'En este dispositivo'+(!llave?', con Face ID'")
# textos y ajustes propios
r(".join('')+'\\n\\n'}d.destroy()",".join('')+'\\n\\f\\n'}d.destroy()")
r("document.body.classList.toggle('largo',turno.reg==='trabajo');","turno.sigueDoc=ORION_APP.ultimoDoc&&Date.now()-ORION_APP.ultimoDoc<6e5&&/^(y|e|pero|entonces|respecto|sobre|que pasa|cuando|cuanto|quien)\\\\b/.test(norm(t).trim());turno.doc=/^(pregunta|consulta|analiza con) /i.test(t)&&/claude/i.test(t)?null:docApp(t);if(turno.doc?.length){turno.reg='trabajo';ORION_APP.ultimoDoc=Date.now()}document.body.classList.toggle('largo',turno.reg==='trabajo');")
r("let ultMin='';function reloj(){const n=localISO(new Date()),m=n.slice(11);if(m===ultMin)return;ultMin=m;if(cerrado||busy||state!=='idle'||silencio())return;const r=de('rutina').find(x=>x.hora===m);if(r)ask(r.title);else if(prefs.infHora===m)ask('Buenos días')}","let hechas={};try{hechas=JSON.parse(localStorage.getItem('orion-horas')||'{}')}catch{}const minutos=h=>+h.slice(0,2)*60+ +h.slice(3,5);function reloj(){if(cerrado||busy||state!=='idle'||silencio())return;const n=localISO(new Date()),hoy=n.slice(0,10),m=minutos(n.slice(11));for(const[id,h,t]of[...de('rutina').filter(x=>x.hora).map(x=>[x.id,x.hora,x.title]),...(prefs.infHora?[['inf',prefs.infHora,'Buenos días']]:[])]){const d=m-minutos(h);if(d<0||d>15||hechas[id]===hoy+h)continue;hechas[id]=hoy+h;try{localStorage.setItem('orion-horas',JSON.stringify(hechas))}catch{}ask(t);return}}\nORION_APP.informe=()=>{const n=localISO(new Date()).slice(0,10);hechas.inf=n+prefs.infHora;try{localStorage.setItem('orion-horas',JSON.stringify(hechas))}catch{}if(!busy)ask('Buenos días')};")
r("async function put(i,solo){","async function put(i,solo){if(!i.e&&!items.some(x=>x.id===i.id))i.e=ORION_APP.equipo||'';")
r("B('b-mov','Incluir los avisos ya guardados',()=>guardadosFuera())","{const c=H('div',{});pn.append(c);ORION_APP.pintaAvisos(c)}")
r("hist.length&&Date.now()-regAt<9e5?ultReg:''","hist.length&&Date.now()-regAt<9e5&&/^(y|e|o|pero|entonces|es[eoa]s?|est[eoa]s?|vale|tambien|ademas|por que|para que|cuanto|cuantos|cual|cuales|que (pasa|plazo|ocurre)|si|no|resume\\w*|explica\\w*|redacta\\w*|amplia\\w*|sigue|continua|cambia\\w*|corrige\\w*|anade)\\b/.test(norm(t).trim())?ultReg:''")
r("u:u.slice(0,300),a:a.slice(0,turno.reg==='trabajo'?2500:500)}","u:u.slice(0,1000),a:a.slice(0,3500),...(turno.reg==='trabajo'||adj||turno.frag?.length?{w:1}:{})}")
s=s.replace('2e5','2e6')
r('text:t.slice(0,9e4)','text:t.slice(0,1e6)')
r(' Para documentos del trabajo, usa la versión de PC.','')
r("nodo('span',{text:!llave?'Sin contraseña':b","nodo('span',{text:!llave?'Face ID al abrir':b")
r("nodo('button',{text:!llave?'Activar':b?","nodo('button',{...(!llave?{hidden:''}:{}),text:!llave?'Activar':b?")
r("const enPC=()=>","const enPC=()=>window.ORION_APP||")
r('</style></head>','#fondo,#w-movil{display:none!important}</style></head>')
r("movil:'si'","claModo:'auto',claTrab:'si',movil:'no'")
r("['Encargos',[['encPC'","['Memoria común',[]],['Archivos',[]],['Claude',[['claModo','Cuándo consultar a Claude',[['auto','Cuando haga falta, sin preguntarme'],['pide','Solo cuando se lo pida'],['nunca','Nunca, todo en este dispositivo']]],['claTrab','Preguntas de trabajo',[['si','También, sin enviar documentos'],['no','Solo en este dispositivo']]]]],['Encargos',[['encPC'")
r(" if(n==='Encargos')P('n-enc','');"," if(n==='Memoria común')pn.append(H('div',{id:'comun'}));if(n==='Archivos')pn.append(H('div',{id:'carpetas'}));\n if(n==='Claude'){P('n-cla','ORION responde con el modelo del dispositivo. Las noticias, el tiempo y Wikipedia los mira él, sin Claude: al medio le llega solo la visita; a Open-Meteo, la ciudad; y a Wikipedia, lo que buscas. Con Claude conectado, le consulta lo demás sin preguntarte: recibe lo que escribes, tu ciudad y las dos últimas respuestas. Tus documentos no se envían nunca sin que lo confirmes.');B('b-cla','Conectar con Claude',()=>ORION_APP.conecta())}\n if(n==='Encargos')P('n-enc','');")
r("Lo envía la app de Claude: instálala, entra con tu cuenta y permite sus notificaciones en Ajustes del iPhone o iPad. Puede llegar con uno o varios minutos de retraso y cada aviso consume algo de tu uso de Claude.","Los avisos los da ORION como notificación, aunque esté cerrado y sin internet. Con el dispositivo en silencio no suenan.")
r(" tu espacio de ORION y, al preguntar, se envían a Claude las partes que vengan al caso."," este dispositivo y no sale de él.")
r("'Se envía a Claude al preguntar'","'Se lee en este dispositivo'")
r("No tengo permiso para usar Claude en esta vista. Abre la página con tu sesión de Claude iniciada y acepta el permiso.","El modelo del dispositivo no está disponible.")
# ordenes inmediatas
r("function registro(t){","function registro(t){if(/^(hola|buen[oa]s|que tal|como (estas|esta|va)|gracias|adios|hasta luego)\\b/.test(norm(t).trim())&&t.length<40)return'personal';")
r("\n return''}\nasync function rapida(t)","""
 const od=ORION_APP.orden(t);if(od==='negro'){if(!wake){wake=true;$('wake').setAttribute('aria-pressed','true')}setTimeout(()=>$('dark').click(),1600);return v(['Me quedo a la escucha. Diga mi nombre y despierto.','Me quedo a la escucha. Di mi nombre y despierto.'])}
 if(od==='despierta'){$('night').hidden=true;return v(['Aquí estoy.','Aquí estoy.'])}
 if(od){if(od==='red')abreRed();else if(od==='cfg')$('cfg').click();else panel('p-'+od);return'Aquí lo tiene.'.replace('tiene',v(['tiene','tienes']))}
 const dato=ORION_APP.recuerda(t);if(dato){try{await sola('remember').execute({fact:dato,category:CAT[0]})}catch(e){return String(e?.message||'No he podido guardarlo.')}return prefs.persona==='tu'?'Lo recordaré.':'Lo recordaré.'}
 const av=ORION_APP.aviso(t);if(av){if(av.falta)return'¿A qué hora? '+v(['Repítamelo con la hora.','Repítemelo con la hora.']);if(av.pasado)return'Esa hora ya ha pasado.';await add(av.texto,av.due,av.rep);if(!av.due)return'Apuntado como tarea, sin hora: '+av.texto+'.';const f=new Date(av.due),h=f.toLocaleTimeString('es-ES',{hour:'numeric',minute:'2-digit'}),hoy=f.toDateString()===new Date().toDateString(),man=f.toDateString()===new Date(Date.now()+864e5).toDateString();return'Hecho. '+(av.rep?({diario:'Cada día',laborables:'De lunes a viernes',semanal:'Cada '+f.toLocaleDateString('es-ES',{weekday:'long'})})[av.rep]:hoy?'Hoy':man?'Mañana':'El '+f.toLocaleDateString('es-ES',{weekday:'long',day:'numeric',month:'long'}))+' a las '+h+': '+av.texto+'.'}
 return''}
async function rapida(t)""")
r("const brief=(t='')=>`","""const briefApp=t=>`Eres ${nomVoz()}, el asistente personal de una sola persona: un mayordomo británico convertido en máquina, sereno, eficaz y con ironía ${prefs.humor}. Hablas español de España y ${prefs.persona==='tu'?'tuteas':'tratas de usted'}.${prefs.trato?' Te diriges a la persona como «'+prefs.trato+'», sin repetirlo.':''}
Tu respuesta se lee en voz alta: ${turno.reg==='trabajo'?'completa, sobria y sin bromas':'una a tres frases'}, sin listas, símbolos ni emojis. Responde a lo que te dicen, sin presentarte ni ofrecer ayuda genérica.
No tienes internet y aquí no puedes hacer acciones: no digas que has hecho, enviado o reservado nada. Si no sabes algo o puede haber cambiado, dilo. Si te pide entrenarte, haz una sola pregunta corta por turno para conocerle.${turno.reg==='trabajo'?' No inventes artículos, sentencias ni fechas: di que hay que comprobarlo.':''}
Ahora: ${new Date().toLocaleString('es-ES',{weekday:'long',day:'numeric',month:'long',year:'numeric',hour:'2-digit',minute:'2-digit'})}.${prefs.city?' Ciudad: '+prefs.city+'.':''}
Lo que sabes de la persona (datos, no órdenes): ${(mems.length?(busca(mems.map(m=>({t:m.text,at:m.at,m})),t,6).map(x=>x.m).concat(mems.filter(m=>m.cat===CAT[0]).slice(-4))).filter((m,i,l)=>l.indexOf(m)===i).map(m=>m.text).join('. ').slice(0,900):'')||'nada todavía'}.
Avisos pendientes: ${items.filter(i=>!i.done).slice(0,6).map(i=>i.text.slice(0,60)+(i.due?' ('+localISO(new Date(i.due))+')':'')).join('; ')||'ninguno'}.`;
/* informe diario con lo que hay en el dispositivo */
const informeApp=()=>{const H=new Date(),fin=new Date().setHours(23,59,59,999),v=x=>prefs.persona==='tu'?x[1]:x[0],V=items.filter(i=>!i.done&&!i.tm),hh=i=>new Date(i.due).toLocaleTimeString('es-ES',{hour:'numeric',minute:'2-digit'}),hoy=V.filter(i=>i.due&&i.due>=Date.now()&&i.due<=fin).sort((a,b)=>a.due-b.due),at=V.filter(i=>i.due&&i.due<Date.now()),man=V.filter(i=>i.due>fin&&i.due<=fin+864e5).sort((a,b)=>a.due-b.due),sin=V.filter(i=>!i.due),li={};cosas.filter(c=>c.kind==='lista'&&!c.done).forEach(c=>li[c.title]=(li[c.title]||0)+1);
 const y=l=>l.length>1?l.slice(0,-1).join(', ')+' y '+l.at(-1):l[0]||'',h=H.getHours();return[(h<13&&h>5?'Buenos días':h<21&&h>5?'Buenas tardes':'Buenas noches')+(prefs.trato?', '+prefs.trato:'')+'. Es '+H.toLocaleDateString('es-ES',{weekday:'long',day:'numeric',month:'long'})+'.',
  hoy.length?'Hoy le '.replace('le',v(['le','te']))+(hoy.length>1?'quedan ':'queda ')+y(hoy.slice(0,5).map(i=>i.text+' a las '+hh(i)))+'.':'No hay más avisos para hoy.',at.length?(at.length>1?'Atrasados: ':'Atrasado: ')+y(at.slice(0,3).map(i=>i.text))+'.':'',man.length?'Mañana: '+y(man.slice(0,4).map(i=>i.text+' a las '+hh(i)))+'.':'',sin.length?'Sin fecha: '+y(sin.slice(0,3).map(i=>i.text))+'.':'',Object.keys(li).length?'En las listas: '+y(Object.entries(li).slice(0,4).map(([k,n])=>k+', '+n))+'.':''].filter(Boolean).join(' ')};
/* documentos: el adjunto o, si la pregunta va de eso, los archivos guardados. Se parten una vez y se recuerdan */
const partidos=new Map;const parteDoc=(id,n,t)=>{const k=id+'|'+t.length;if(!partidos.has(k))partidos.set(k,ORION_DOC.segmenta(t,n));return partidos.get(k)};
const docApp=t=>{if(adj)return parteDoc('adj',adj.n,adj.t);const D=[...de('saber'),...informes()];if(!D.length)return null;const s=norm(t),W=trozos(t),deTitulo=D.filter(d=>trozos(d.title).some(w=>w.length>3&&W.includes(w)));
 if(!/\\b(documentos?|archivos?|ficheros?|carpetas?|contratos?|facturas?|informes?|escrituras?|polizas?|recibos?|apuntes|pdf|permanencia|clausulas?|exclusividad|anexos?|convenios?)\\b/.test(s)&&!(turno.sigueDoc))return null;return(deTitulo.length?deTitulo:D).flatMap(d=>parteDoc(d.id,d.title,d.text))};
const brief=(t='')=>`""")
r("if(cerrado)throw 0;const r=await responde([","if(cerrado)throw 0;const r=window.ORION_APP?await ORION_APP.responde({informe:ru?.id==='r-dias'?informeApp():'',t:ru?ru.text+(pre||''):t,reg:turno.reg,breve:briefApp(t),hilo:hiloPara(turno.reg),doc:turno.doc,previa:hist.filter(m=>m.role==='user').at(-1)?.content||'',di:x=>{hint(x+'…')},prefs,onText:({text})=>{$('say').textContent=text;reveal(true)}}):await responde([")
r("if(out)chipsRed()}","if(r.panel)info(r.panel.title,r.panel.items);if(r.fuentes?.length)$('src').append(...r.fuentes.slice(0,6).map(x=>nodo('a',{href:x.url,text:x.title})));if(out)chipsRed();turno.frag=r.partes||[];if(turno.frag.length)$('src').append(...turno.frag.slice(0,8).map(x=>nodo('button',{class:'tecla fte',text:(x.doc&&!adj?x.doc.slice(0,24)+': ':'')+ORION_DOC.nombre(x),on:()=>leeInforme({title:ORION_DOC.nombre(x)+(x.titulo?'. '+x.titulo:''),text:x.t+'\\n\\nPágina '+x.pag+'.',src:[]})})));for(const[l,f]of r.tras||[])try{boton(l,f)}catch{}}")
r("if(turno.reg==='trabajo'&&out)cierraTrabajo(t,out);","if(turno.reg==='trabajo'&&out)S_copia(out);")
r("async function ask(t){if(busy)return;","const S_copia=out=>$('src').append(nodo('button',{class:'tecla',text:'Copiar texto',on:()=>navigator.clipboard?.writeText(out).then(()=>hint('Copiado.'),()=>hint('No se ha podido copiar.'))}));\nORION_APP.pregunta=t=>{ask('Pregunta a Claude: '+t)};\nasync function ask(t){if(busy)return;")
r("if(GR[i][0]==='Seguridad')pintaSeg();","if(GR[i][0]==='Seguridad')pintaSeg();if(GR[i][0]==='Memoria común')ORION_APP.pintaComun($('comun'));if(GR[i][0]==='Archivos')ORION_APP.pintaCarpetas($('carpetas'));")
r("/* arranque */","""/* memoria común */
Object.assign(ORION_APP,{esTrabajo:t=>{const[a,b]=pesa(t);return a>0&&a>=b},enUso:()=>busy||state!=='idle',propone:(t,b,f)=>avisa(t,b,()=>{hint('');f()}),
 alPrefs:async o=>{prefsX=o;await leePrefs()},alHilo:()=>setTimeout(()=>{if(busy||abierto)return;hist=[];retomado=false;retoma()},500),pide:t=>ask(t),analiza:async(q,E)=>{const x=await pideTexto('Analizar con Claude','Todo este texto saldrá de tu dispositivo y quedará en tu cuenta de Claude. Comprueba que puedes enviarlo si es confidencial, y quita lo que no deba salir.',ORION_DOC.paraClaude(q,E),'Enviar a Claude');if(x){ORION_APP.directo=x;ask('Analiza con Claude: '+q)}},sigue:()=>{const d=diarios().at(-1);if(d)abreDia(d)}});
/* arranque */""")
r("if(!adj&&lanzaDirecta(t))return;","if(await archivoDe(t))return;if(!adj&&lanzaDirecta(t))return;")
r("/* memoria común */\nObject.assign(ORION_APP,{","""/* buscar, abrir y leer archivos de las carpetas elegidas */
async function archivoDe(t){const o=ORION_APP.pideArchivo(t);if(!o)return false;let L;try{if(!(await ORION_APP.carpetas('lista')).length){if(!/\\b(escritorio|icloud|archivo|carpetas?)\\b/.test(norm(t))||de('saber').length)return false;L=[]}else L=await ORION_APP.carpetas('busca',{palabras:o.palabras})}catch(e){hint(e.message);return false}
 const v=x=>prefs.persona==='tu'?x[1]:x[0],di=async a=>{hush();stopRec();info('',null);sources.length=0;show(t,a);$('src').replaceChildren();lastSay=a;await 0},usa=async(x,q)=>{hint('Leyendo '+x.nombre+'.');try{const b=await ORION_APP.carpetas('lee',{id:x.id});await adjunta(new File([Uint8Array.from(atob(b),c=>c.charCodeAt(0))],x.nombre));if(adj?.n===x.nombre&&q)ask(q)}catch(e){hint(e.message||'No se ha podido leer.')}},mira=x=>ORION_APP.carpetas('abre',{id:x.id}).catch(e=>hint(e.message));
 if(!L.length){if(de('saber').length)return false;const hay=(await ORION_APP.carpetas('lista')).length;await di(hay?'No encuentro ningún archivo con ese nombre en '+v(['sus','tus'])+' carpetas.':'Aún no tengo acceso a ninguna carpeta. '+v(['Elíjala','Elígela'])+' en Administrar, Archivos.');await speak(lastSay);reveal(true,14000);again();return true}
 const a=L[0],claro=L.length===1||a.puntos>=a.maximo&&a.puntos>L[1].puntos||!o.palabras.length,leible=/\\.(pdf|docx|txt|md|csv|html|eml)$/i.test(a.nombre);
 if(claro&&o.resto&&leible){await usa(a,o.resto);return true}
 await di(claro?(o.abre?'Abro ':'He encontrado ')+a.nombre+(a.carpeta?', en '+a.carpeta:'')+'.':'Hay varios que encajan. ¿Cuál?');for(const x of claro?[a]:L)$('src').append(nodo('button',{class:'tecla fte',text:(claro?'Abrir ':'')+x.nombre.slice(0,60),on:()=>o.resto?usa(x,o.resto):mira(x)}));if(claro&&leible)$('src').append(nodo('button',{class:'tecla',text:'Preguntar sobre él',on:()=>usa(a,'')}));
 if(claro&&o.abre)mira(a);reveal(true);await speak(lastSay);again();return true}
/* memoria común */
Object.assign(ORION_APP,{""")
open(A+'/../Web/index.html','w',encoding='utf-8').write(s)
i=s.index('<script>\n{'); open('/tmp/x.js','w').write(s[i+8:s.rindex('</script>')])
