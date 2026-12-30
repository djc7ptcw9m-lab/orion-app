"""Adapta la versión web de ORION a la app: mismo diseño, servicios del dispositivo."""
import os,re
A=os.path.dirname(os.path.abspath(__file__))
s=open(A+'/index.html',encoding='utf-8').read()
def r(a,b,n=1):
    global s
    assert s.count(a)==n,(s.count(a),a[:90]); s=s.replace(a,b)
r('<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Saira+Semi+Condensed:wght@200;300;400&display=swap">','<style>'+''.join("@font-face{font-family:'Saira Semi Condensed';font-weight:%d;src:url(letra/%d.woff2)}"%(w,w) for w in(200,300,400))+'</style>')
r('<link rel="artifact-thumbnail" href="thumb.png">\n','')
# voz del dispositivo
r('function vLoad(){if(vReady)return vReady;','function vLoad(){vOk=true;return vReady??=Promise.resolve();')
r("async function ownSay(t){const me=turn;","async function ownSay(t){used='voz propia';return ORION_APP.habla(t,prefs);const me=turn;")
r('<script src="doc.js"></script><script src="motor.js"></script><script src="orden.js"></script><script src="qwen.js"></script><script src="norma.js"></script><script src="archivos.js"></script><script src="nube.js"></script><script src="obra.js"></script><script src="gestos.js"></script>','<script src="app.js"></script><script src="doc.js"></script><script src="orden.js"></script><script src="qwen.js"></script><script src="norma.js"></script><script src="archivos.js"></script><script src="fuentes.js"></script><script src="motor.js"></script><script src="comun.js"></script><script src="obra.js"></script><script src="ruta.js"></script><script src="gestos.js"></script>')
r("const level=()=>{","const level=()=>{if(ORION_APP.nivel>=0)return ORION_APP.nivel;")
r("const vStop=()=>{","const vStop=()=>{ORION_APP.calla();")
# oido del dispositivo
r("r.continuous=wake&&!iOS","r.continuous=wake;ORION_APP.pausa=+prefs.pausa||1.5;ORION_APP.nombre=nomVoz()")
r("(iOS&&!e.results","(false&&!e.results")
r("if(!iOS)await speak(s)","await speak(s)")
r("2000:iOS?450:250","2000:450")
r("Micrófono no disponible en la app de Claude. Alternativas, abrir la página en Safari o utilizar el dictado del teclado.","Micrófono no disponible. Requiere los permisos Micrófono y Reconocimiento de voz en los Ajustes del sistema.")
r("'Copiar enlace',()=>navigator.clipboard?.writeText('https://claude.ai/artifact/TU-ORION').then(()=>hint('Enlace copiado. Pégalo en Safari.'),()=>hint('No se ha podido copiar.'))","'Abrir Ajustes',()=>open('app-settings:')")
# seguridad: Face ID del sistema
r("async function pinGate(para){","async function pinGate(para){return ORION_APP.identifica(para);")
r("{P('n-seg','');B('b-prot'","{P('n-seg','Autenticación con Face ID o código del dispositivo al iniciar, tras cinco minutos en segundo plano y al acceder a Administrar. Los datos permanecen en el almacenamiento cifrado de la app.')}else if(0){B('b-prot'")
r("(window.ORION_LOCAL||enLocal()?'Modelo local':ultMod?nomMod(ultMod):'Claude')+(!llave?', sin contraseña'","'En este dispositivo'+(!llave?', con Face ID'")
# el menú de anillos no ofrece lo que la app no tiene
r("[['inv','Investigar',118,aFondo],...","[...")
# textos y ajustes propios
r("document.body.classList.toggle('largo',tu.reg==='trabajo');","tu.sigueDoc=ORION_APP.ultimoDoc&&Date.now()-ORION_APP.ultimoDoc<6e5&&/^(y|e|pero|entonces|respecto|sobre|que pasa|cuando|cuanto|quien)\\\\b/.test(norm(t).trim());if(!/^(pregunta|consulta|analiza con) /i.test(t)||!/claude/i.test(t)){tu.doc=docApp(t);const cn=await con(tu,()=>conNorma(t,6000));if(cn){tu.norma=cn;tu.doc=[...(tu.doc||[]),...cn.L.flatMap(x=>parteDoc('n-'+x.f.id+x.r,ORION_NORMA.ref(x),x.r+'\\n'+x.t))]}}if(tu.doc?.length){tu.reg='trabajo';ORION_APP.ultimoDoc=Date.now()}document.body.classList.toggle('largo',tu.reg==='trabajo');")
r("async function put(i,solo){","async function put(i,solo){if(!i.e&&!items.some(x=>x.id===i.id))i.e=ORION_APP.equipo||'';")
r("B('b-mov','Reprogramar avisos existentes',()=>guardadosFuera())","{const c=H('div',{});pn.append(c);ORION_APP.pintaAvisos(c)}")
r("nodo('span',{text:!llave?'Sin contraseña':b","nodo('span',{text:!llave?'Face ID al abrir':b")
r("nodo('button',{text:!llave?'Activar':b?","nodo('button',{...(!llave?{hidden:''}:{}),text:!llave?'Activar':b?")
r("const enPC=()=>","const enPC=()=>window.ORION_APP||")
import re as _re
_m=_re.search(r"P\('n-bur','((?:[^'\\\\]|\\\\.)*)'\)",s);s=s[:_m.start(1)]+'La lectura de pantalla en otras apps encadena «Hacer captura de pantalla» con «Preguntar a ORION por la pantalla». El atajo se asigna en Ajustes, Accesibilidad, Atajos vocales.'+s[_m.end(1):]
r('</style></head>','#fondo,#w-movil{display:none!important}</style></head>')
r("if(!window.ORION_LOCAL){const a=H('a',{class:'mas',id:'b-ven'","if(0){const a=H('a',{class:'mas',id:'b-ven'")
r("Transferencia directa de contenido entre dispositivos con ORION abierto e identificado. Admite documentos, respuestas, datos, resultados en pantalla, red neuronal y panel. Cifrado AES-GCM con clave derivada de la contraseña. Disponible únicamente entre páginas web de ORION.","Transferencia directa de contenido entre dispositivos con ORION abierto e identificado. Admite documentos, respuestas, datos, resultados en pantalla, red neuronal y panel. Conexión por red local con cifrado de extremo a extremo entre la app y la versión para ordenador. Requiere la memoria común en ambos equipos.")
r("Una segunda ventana de ORION permite repartir el contenido entre monitores. La ventana se coloca manualmente en la pantalla de destino.","Salida por cable o AirPlay con la duplicación de pantalla activa. ORION se muestra en la pantalla externa sin abrirse en ella. Requiere iPadOS 27. El modo ampliado no admite esta función.")
r("movil:'si'","claModo:'auto',claTrab:'si',movil:'no',isla:'auto'")
r("['Modelo',[['solo','Conexión',[['no','Órbita'],['si','Local']]],['qwen','Motor de respuesta',[['no','Claude'],['trabajo','Local en trabajo, Claude en el resto']]],['modelo','Modelo del terminal principal',MODELOS],['modelo2','Modelo de los demás terminales',MODELOS],['mente','Nivel de procesamiento',[['default','Estándar'],['complex','Alto, con mayor latencia']]]]]","['Archivos',[]],['Modelo',[['solo','Conexión',[['no','Órbita'],['si','Local']]],['qwen','Modelo del dispositivo',[['no','Apple'],['si','Qwen']]],['isla','Isla dinámica',[['auto','Con temporizador o consulta en curso'],['siempre','Permanente'],['no','Desactivada']]],['claModo','Derivación a Claude',[['auto','Automática'],['pide','Bajo petición'],['nunca','Desactivada']]],['claTrab','Consultas profesionales',[['si','Derivables, sin documentos'],['no','Solo en el dispositivo']]],['mente','Nivel de procesamiento',[['default','Estándar'],['complex','Alto']]]]]")
r("['Modelo',['Modelo','Encargos']],['Datos',['Memoria','Biblioteca','Datos']]","['Modelo',['Modelo']],['Datos',['Archivos','Memoria','Datos']]")
r("'trato','persona','ironia','filo','notes','city','infHora','temas','movil','voice','robot','tone','rate','hablar','modelo','modelo2','encTxt','memAuto','diario','auto',","'isla','claModo','claTrab','trato','persona','ironia','filo','notes','city','infHora','temas','voice','robot','tone','rate','hablar','memAuto','diario',")
r("if(n==='Memoria común'){P('n-com',","if(n==='Memoria común')pn.append(H('div',{id:'comun'}));else if(n==='Archivos')pn.append(H('div',{id:'carpetas'}));else if(n==='Modelo'){P('n-cla','Procesamiento en el dispositivo con el modelo de Apple. Las noticias, la meteorología y Wikipedia se consultan en su origen. La derivación automática remite el resto de consultas a Claude con el texto introducido, la localidad y las dos últimas respuestas. Los documentos requieren autorización expresa.');B('b-cla','Configurar la conexión con Claude',()=>ORION_APP.conecta())}else if(0){P('n-com',")
r("Las notificaciones externas se envían mediante tareas programadas de Claude con un retardo de uno o varios minutos. Computan en los límites de uso del plan.","Las notificaciones se programan en el sistema y no requieren conexión ni la app abierta.")
r("El texto se almacena en ORION. Cada consulta transmite a Claude los fragmentos relacionados. Los documentos profesionales confidenciales deben procesarse en la app, que opera en el dispositivo.","El texto se almacena y se consulta en este dispositivo, sin transmisión externa.")
r("'Se envía a Claude al preguntar'","'Se lee en este dispositivo'")
r("Claude no está autorizado en esta vista. Se requiere abrir la página con la sesión iniciada y aceptar el permiso.","El modelo del dispositivo no está disponible.")
# ordenes inmediatas
r("const brief=(t='')=>`","""const briefApp=t=>`Eres ${nomVoz()}, el asistente personal de una sola persona: un mayordomo británico convertido en máquina, sereno y eficaz. ${tonoIr()} Hablas español de España y ${prefs.persona==='tu'?'tuteas':'tratas de usted'}.${prefs.trato?' Te diriges a la persona como «'+prefs.trato+'», sin repetirlo.':''}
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
const docApp=t=>{if(adj)return parteDoc('adj',adj.n,adj.t);const D=[...de('saber'),...informes()];if(!D.length)return null;const s=norm(t),W=trozos(t),deTitulo=D.filter(d=>trozos(d.title).some(w=>w.length>3&&W.includes(w)));
 if(!/\\b(documentos?|archivos?|ficheros?|carpetas?|contratos?|facturas?|informes?|escrituras?|polizas?|recibos?|apuntes|pdf|permanencia|clausulas?|exclusividad|anexos?|convenios?)\\b/.test(s)&&!(turno.sigueDoc))return null;return(deTitulo.length?deTitulo:D).flatMap(d=>parteDoc(d.id,d.title,d.text))};
const brief=(t='')=>`""")
r("n({code:'detenido'}))}),con(tu,()=>responde([","n({code:'detenido'}))}),window.ORION_APP?con(tu,()=>ORION_APP.responde({informe:ru?.id==='r-dias'?informeApp():'',t:ru?ru.text+(pre||''):t,reg:tu.reg,breve:briefApp(t),hilo:hiloPara(tu.reg),doc:tu.doc,previa:hist.filter(m=>m.role==='user').at(-1)?.content||'',di:x=>{hint(x+'…')},prefs,onText:({text})=>{if(ct.signal.aborted)return;$('say').textContent=text;reveal(true)}})):con(tu,()=>responde([")
r("if(out)con(tu,()=>{chipsRed();vuelaFuente()})}","hint('');if(r.panel&&!r.carta)info(r.panel.title,r.panel.items);if(r.fuentes?.length)$('src').append(...r.fuentes.slice(0,6).map(x=>nodo('a',{href:x.url,text:x.title})));if(out)con(tu,chipsRed);tu.frag=r.partes||[];if(tu.frag.length)$('src').append(...tu.frag.slice(0,8).map(x=>nodo('button',{class:'tecla fte',text:(x.doc&&!adj?x.doc.slice(0,24)+': ':'')+ORION_DOC.nombre(x),on:()=>leeInforme({title:ORION_DOC.nombre(x)+(x.titulo?'. '+x.titulo:''),text:x.t+'\\n\\nPágina '+x.pag+'.',src:[]})})));for(const[l,f]of r.tras||[])try{boton(l,f)}catch{}}")
r("if(tu.reg==='trabajo'&&out)con(tu,()=>cierraTrabajo(t,out));","if(tu.reg==='trabajo'&&out)S_copia(out);")
r("async function ask(t,voz_){porVoz=!!voz_;","const S_copia=out=>$('src').append(nodo('button',{class:'tecla',text:'Copiar texto',on:()=>navigator.clipboard?.writeText(out).then(()=>hint('Copiado.'),()=>hint('No se ha podido copiar.'))}));\nORION_APP.pregunta=t=>{ask('Pregunta a Claude: '+t)};\nasync function ask(t,voz_){porVoz=!!voz_;")
r("Seguridad:()=>pintaSeg(),","'Memoria común':()=>ORION_APP.pintaComun($('comun')),Archivos:()=>ORION_APP.pintaCarpetas($('carpetas')),")
r("/* arranque */","""/* memoria común */
{const f=ORION_APP.responde;ORION_APP.responde=async o=>{const t0=Date.now();if(met.d!==dia())cierraMet(),met={d:dia(),n:0,ms:0,mal:0};met.n++;try{const r=await f(o);met.ms+=Date.now()-t0;return r}catch(e){met.mal++;throw e}finally{try{localStorage.setItem('orion-met',JSON.stringify(met))}catch{}setTimeout(pintaSis)}}}
Object.assign(ORION_APP,{esTrabajo:t=>{const[a,b]=pesa(t);return a>0&&a>=b},enUso:()=>busy||state!=='idle',propone:(t,b,f)=>avisa(t,b,()=>{hint('');f()}),
 alPrefs:async o=>{prefsX=o;await leePrefs()},alHilo:()=>setTimeout(()=>{if(busy||abierto)return;hist=[];retomado=false;retoma()},500),pide:t=>ask(t),analiza:async(q,E)=>{const x=await pideTexto('Analizar con Claude','El texto se transmitirá fuera del dispositivo y quedará almacenado en la cuenta de Claude. Deben suprimirse los datos confidenciales no autorizados.',ORION_DOC.paraClaude(q,E),'Enviar a Claude');if(x){ORION_APP.directo=x;ask('Analiza con Claude: '+q)}},sigue:()=>{const d=diarios().at(-1);if(d)abreDia(d)}});
/* arranque */""")

# biblioteca normativa común: la app descarga solo lo que cambia
f=A+'/../normativa/direccion.txt'
if os.path.exists(f):
    d=open(f,encoding='utf-8').read().strip(); assert re.fullmatch(r'https://[\w./-]+/',d),d
    s=s.replace('<script src="app.js"></script>','<script>window.ORION_BIBLIOTECA=\'%s\'</script><script src="app.js"></script>'%d,1)
open(A+'/../Web/index.html','w',encoding='utf-8').write(s)
