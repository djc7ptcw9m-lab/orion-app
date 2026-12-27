/* Lectura de documentos: por cláusulas, buscando por concepto y no solo por palabra. Primero notas de cada parte; después, la conclusión */
(g=>{
const llano=s=>s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'');
const VACIAS=new Set('que con los las del una uno por para como mas pero sus sobre este esta esto cuando donde quien cual cuales hay fue son ser algun alguna algo tiene tengo tenemos respecto documento contrato archivo dice dime puede puedo quiero saber busca comprueba mira adjunto parte partes'.split(' '));
const raiz=w=>w.length>4?w.replace(/(mente|idades|idad|ciones|cion|es|os|as|s|a|o|e)$/,'').slice(0,7):w,palabras=t=>llano(t).replace(/[^\p{L}\p{N}\s]/gu,' ').split(/\s+/).filter(w=>w.length>2&&!VACIAS.has(w)).map(raiz);
/* conceptos: cómo se pregunta y cómo lo escribe un contrato */
const CON=[
 [/exclusiv|competencia|competidor|otra marca|otras marcas|otro proveedor|rival|vender|venta|comprar|proveedor|patrocinador/,'exclusividad',[[/compit\w+|competidor\w*/g,3],[/no (podra|celebrar|colocar|permitir|permitira|suscribir)|ni permitir/g,2],[/no pudiendo/g,3],[/misma categoria/g,3],[/(suministro|disponibilidad) no exclusiv\w+/g,3],[/se obliga a (comprar|vender|adquirir)/g,3],[/en exclusiva|exclusividad/g,3],[/otro tercero|cualquier tercero|patrocinio de terceros/g,2],[/plenamente libre/g,3]]],
 [/isotonic|bebida deportiva|bebidas deportivas|hidrata/,'bebida isotónica',[[/isotonic\w*/g,5],[/bebidas? deportiv\w+/g,4],[/powerade|aquarius|gatorade/g,2],[/banquillo\w*/g,2]]],
 [/permanenc|duracion|cuanto dura|termina|acaba|finaliza|renuev|vigen|hasta cuando|prorrog|renov|vence|caduc|un ano mas|seguir con|dar(me|se|nos)? de baja/,'duración',[[/prorrog\w+|renovacion|renovar\w*/g,5],[/duracion (de|del)|llegado el contrato|entrara en vigor/g,3],[/permanencia|compromiso minimo/g,5],[/fecha (de )?(inicio|fin)/g,3],[/baja anticipada|preaviso/g,3]]],
 [/resol(ver|ucion)|rescin|terminar|terminacion|cancelar|romper|salir del/,'terminación',[[/terminacion|resolucion|resolver|rescindi\w+/g,3],[/incumplimiento/g,2],[/preaviso|notificacion escrita/g,2],[/indemnizacion/g,2]]],
 [/penaliza|multa|indemniza|sancion|incumpl/,'consecuencias',[[/penaliza\w+|clausula penal/g,4],[/indemniza\w+|danos y perjuicios/g,3],[/incumpl\w+/g,2],[/devolver|reducir|liberada de la obligacion/g,2]]],
 [/\bpag(a|o|an|ar|amos|aran?|os)\b|cobr|cuesta|cuanto vale|precio|importe|dinero|factur|econom|euros/,'dinero',[[/\d[\d.]*\s?(€|euros)/g,2],[/contribucion economica|contraprestacion|precio|tarifa/g,2],[/factura\w*|transferencia bancaria|plazo maximo/g,1],[/abonara/g,3]]],
 [/obliga|deber|tenemos que|tengo que|hay que|compromis|compromet/,'obligaciones',[[/se (obliga|compromete)n? a/g,2],[/debera\w*|colocara|incluira|entregara|pondra a disposicion/g,2]]],
 [/confidencial|secreto|puedo contar|divulgar/,'confidencialidad',[[/confidencial\w*/g,3],[/no revelar|devolver|destruir/g,2]]],
 [/ceder|cesion|subcontrat|traspas|subrog/,'cesión',[[/cesion|ceder|cedido/g,3],[/subrog\w+|consentimiento por escrito/g,2]]],
 [/descen|desciend|categoria|bajamos|segunda division/,'categoría',[[/descenso/g,4],[/categoria/g,1],[/militando|milite/g,3]]],
 [/tribunal|juzgado|jurisdic|ley aplicable|demanda|litig/,'jurisdicción',[[/juzgados y tribunales|jurisdiccion|ley aplicable/g,4],[/fuero|arbitraje/g,3]]],
 [/datos personales|rgpd|proteccion de datos/,'datos personales',[[/datos personales|rgpd|2016\/679/g,3]]],
 [/imagen|jugador|marca|logo/,'imagen y marcas',[[/derechos? de imagen|signos distintivos/g,3],[/aprobacion previa|autorizacion/g,2]]],
 [/entradas|localidades|palco|hospitalid|vip/,'hospitalidad',[[/localidades|entradas|hospital\w+|vip/g,3]]],
];
const RESUMEN=/\b(resum\w*|de que (va|trata)|sintesis|puntos (clave|principales)|que (dice|contiene)|explicame|analiza\w*|revisa\w*)\b/,CLAVES=[[/\bobjeto\b/g,3],[/duracion|vigencia/g,2],[/contribucion economica|precio|importe total/g,2],[/no podra|exclusiv\w+|compit\w+/g,2],[/terminacion|resolucion/g,2],[/se (obliga|compromete) a/g,1]];
const M='A-ZÁÉÍÓÚÜÑ';
const TITULO=[
 [new RegExp('^(ANEXO|Anexo|AP[ÉE]NDICE)\\s+([\\dIVXA-Z]{1,4})\\b\\.?\\s*(.*)$'),'z'],
 [new RegExp('^(?:CL[ÁA]USULA|ART[ÍI]CULO|Cl[áa]usula|Art[íi]culo)\\s+([\\w.ªº]+)\\s*[.:–-]*\\s*(.*)$'),'c'],
 [new RegExp('^(\\d{1,2})\\s?\\.\\s?[-–]?\\s+(['+M+'][^a-záéíóúñ]{3,}|['+M+'][^.;,]{2,70}\\.?)$'),'c'],
 [new RegExp('^(\\d{1,2}\\s?\\.\\s?\\d{1,2})\\s?\\.?\\s?[-–]?\\s*(['+M+'].*)$'),'s'],
];
/* páginas separadas por \f; los encabezados y pies que se repiten se quitan */
function limpia(t){const P=t.split('\f').map(p=>p.replace(/([^\s])(Docusign Envelope ID)/g,'$1\n$2').split('\n').map(l=>l.replace(/\s+/g,' ').trim())),n={};
 if(P.length>3)for(const p of P)for(const l of new Set(p))if(l.length>3&&l.length<120)n[l]=(n[l]||0)+1;
 return P.map(p=>p.filter(l=>!(n[l]>P.length*.4)&&!/^(Docusign Envelope ID|Classification -|P[áa]gina \d+( de \d+)?$|\d{1,3}$)/i.test(l)))}
function segmenta(t,doc=''){const S=[];let z='',c=null,s=null;const abre=(ref,ti,pag)=>{s={doc,zona:z,ref,titulo:ti,pag,L:[]};S.push(s)};
 let fin=false;limpia(t).forEach((p,i)=>{let ant='';for(const l of p){if(/^(Certificate Of Completion|Certificado de finalizaci[óo]n)/i.test(l)&&i>1)fin=true;if(fin)return;const previa=ant;ant=l;if(!l){s?.L.push('');continue}let h=null;for(const[r,q]of TITULO){const m=l.match(r);if(m){h=[q,m];break}}
   if(h){const[q,m]=h;if(q==='z'){if(l.length>90||/[.;:,]$/.test(l)||(m[1]!=='ANEXO'&&previa)||(m[3]&&!new RegExp('^[-–:.]?\\s*['+M+']').test(m[3]))){s?.L.push(l);continue}z='Anexo '+m[2];c=null;abre('',m[3]||'',i+1);continue}
    if(q==='c'){const largo=m[2].length>75;c=[m[1].replace(/\s|[.:]$/g,''),largo?'':m[2].replace(/[.:]$/,'')];abre(c[0],c[1],i+1);if(largo)s.L.push(m[2]);continue}
    if(q==='s'){const corto=m[2].length<75&&!/[a-záéíóú]{3,} [a-záéíóú]+ [a-záéíóú]+ [a-záéíóú]+ [a-záéíóú]+ [a-záéíóú]+ [a-záéíóú]+/.test(m[2]);abre(m[1].replace(/\s/g,''),corto?m[2].replace(/[.:]$/,''):c?.[1]||'',i+1);if(!corto)s.L.push(m[2]);continue}}
   if(!s)abre('','',i+1);
   /* títulos sin número dentro de los anexos */
   if(z&&new RegExp('^['+M+'][^.;:]{4,60}$').test(l)&&(s.L.length===0||s.L.at(-1)===''||/[.:]$/.test(s.L.at(-1)))&&!/\d{3}|€/.test(l)&&l.split(' ').length>1&&s.L.join(' ').length>250){abre(s.ref,l,i+1);continue}
   s.L.push(l)}});
 const O=[];for(const x of S){const T=x.L.join('\n').replace(/([^\n.:;])\n(?=\S)/g,'$1 ').replace(/\n{2,}/g,'\n').trim();if(T.length<25)continue;const{L,...b}=x;
  if(T.length<=1500){O.push({...b,t:T});continue}
  let a='';for(const f of T.match(/[\s\S]{1,700}(?:[.;:]\s|\n|$)|[\s\S]{1,700}/g)||[]){if(a.length+f.length>1400){O.push({...b,t:a.trim()});a=''}a+=f}if(a.trim())O.push({...b,t:a.trim()})}
 /* lo muy corto y sin título propio se une a lo anterior de su misma cláusula */
 const R=[];for(const x of O){const p=R.at(-1);if(p&&x.t.length<160&&p.zona===x.zona&&p.doc===x.doc&&(p.ref===x.ref||!x.ref)&&p.t.length<1200){p.t+='\n'+(x.titulo&&x.titulo!==p.titulo?x.titulo+': ':'')+x.t;continue}R.push(x)}
 R.forEach((x,i)=>{x.i=i;x.b=llano(x.titulo+' '+x.t);x.w=palabras(x.titulo+' '+x.titulo+' '+x.t)});return R}
const nombre=x=>[x.zona,x.ref&&(x.zona?'punto ':'cláusula ')+x.ref,!x.zona&&!x.ref&&'página '+x.pag].filter(Boolean).join(', ').replace(/^./,c=>c.toUpperCase());
function elige(S,q,extra=[],n=6){const p=llano(q),C=CON.filter(c=>c[0].test(p)),res=RESUMEN.test(p)&&!C.length,Q=[...new Set(palabras(q))].map(w=>[w,1]).concat([...new Set(extra.flatMap(palabras))].filter(w=>!palabras(q).includes(w)).map(w=>[w,.45]));
 const m=S.reduce((s,x)=>s+x.w.length,0)/S.length||1,df={};for(const[w]of Q)df[w]=S.filter(x=>x.w.includes(w)).length;
 for(const x of S){let k=0;for(const[w,v]of Q){const f=x.w.filter(y=>y===w).length;if(f)k+=v*Math.log(1+(S.length-df[w]+.5)/(df[w]+.5))*f*2.5/(f+1.5*(.3+.7*x.w.length/m))}
  let a=0;for(const[,no,R]of C){let y=0;for(const[r,v]of R){const f=(x.b.match(r)||[]).length;if(f)y+=v*Math.min(2,f)}a+=(no==='obligaciones'&&C.length>1?.3:1)*Math.min(12,y)}
  if(res)for(const[r,v]of CLAVES)if(x.b.match(r))a+=v;
  x.k=k+a*.9}
 const O=[...S].sort((a,b)=>b.k-a.k),top=O[0]?.k||0,E=O.filter(x=>x.k>0&&x.k>Math.min(top,12)*.28).slice(0,n);
 /* si una cláusula remite a un anexo breve que define términos, también se lee */
 for(const x of E.slice(0,4))for(const y of x.t.matchAll(/Anexo\s+(\d+|[IVX]+)/gi)){const z='Anexo '+y[1],L=S.filter(o=>o.doc===x.doc&&o.zona===z);if(L.length&&L.reduce((s,o)=>s+o.t.length,0)<900)for(const o of L)if(!E.includes(o)&&E.length<n+2)E.push(o)}
 return E.sort((a,b)=>a.doc<b.doc?-1:a.doc>b.doc?1:a.i-b.i)}
const NOTA='Lees una parte de un documento y tomas notas para responder a una pregunta. Escribe de una a tres notas cortas, con tus palabras: quién debe o puede hacer qué, y con qué límite o excepción. Usa los nombres de las partes. No copies párrafos. No opines. Si esta parte no ayuda a responder, escribe solo: NADA';
const FINAL=(trato)=>'Eres Orión, un asistente jurídico riguroso que '+trato+' a la persona. Respondes a su pregunta a partir de las notas tomadas del documento.\nPrimero la conclusión, en una o dos frases: sí, no o en parte, y por qué. Después, en un párrafo aparte, a qué obliga en concreto. Después, los límites y excepciones. Pon entre paréntesis la cláusula de cada afirmación.\nRazona con las notas, no las copies una a una. No añadas nada que no esté en ellas. Si falta algo o es dudoso, dilo. Sin listas ni símbolos.';
async function responde({S,q,modelo,previa='',trato='trata de usted',di=()=>{},onText}){
 const sigue=/^(y|e|pero|entonces|respecto|sobre)\b/.test(llano(q).replace(/^[^a-z]+/,''))&&previa,Q=sigue?q+' (sigue a la pregunta: '+previa.slice(0,150)+')':q;let extra=[];di('Pensando qué buscar');
 try{const r=await modelo('Ayudas a buscar en un documento formal. Responde solo con palabras separadas por comas.','Pregunta: '+Q+'\nEscribe de 6 a 10 palabras o expresiones cortas que usaría un contrato para tratar ese asunto, con sinónimos y términos legales:');extra=r.split(/[,;\n]/).map(x=>x.replace(/^[\s\d.*-]+/,'').trim()).filter(x=>x.length>3&&x.length<40).slice(0,10)}catch(e){if(e?.code==='sin_modelo')throw e}
 const E=elige(S,q,sigue?[...extra,previa]:extra);if(!E.length)return{text:'No encuentro en el documento nada que trate de eso.',partes:[]};
 const N=[],U=[];for(const x of E){di('Leyendo '+nombre(x).toLowerCase()+(x.titulo?': '+x.titulo.toLowerCase().slice(0,50):''));let r='';try{r=(await modelo(NOTA,'Pregunta: '+Q+'\n\nParte del documento ('+nombre(x)+(x.titulo?', '+x.titulo:'')+'):\n'+x.t.slice(0,1600)+'\n\nNotas:')).trim()}catch(e){if(e?.code==='sin_modelo')throw e;continue}
  if(!r||/^\W*nada\b/i.test(r)||r.length<8)continue;N.push('('+nombre(x)+') '+r.replace(/\s*\n+\s*/g,' ').slice(0,520));U.push(x)}
 if(!N.length)return{text:'He leído las partes más próximas y ninguna responde a eso con claridad. Puede revisarlas en los botones.',partes:E};
 di('Sacando conclusiones');let t=await modelo(FINAL(trato),'Pregunta: '+Q+'\n\nNotas:\n'+N.join('\n').slice(0,4200)+'\n\nRespuesta:',onText);t=t.replace(/^\s*respuesta\s*:\s*/i,'').trim();return{text:t,partes:U.length?U:E,notas:N}}
const paraClaude=(q,E)=>'Responde a esta pregunta sobre un documento. Primero la conclusión; después a qué obliga, los límites y las dudas, citando la cláusula. Usa solo lo que sigue y di qué falta.\n\nPREGUNTA: '+q+'\n\nPARTES DEL DOCUMENTO:\n'+E.map(x=>'['+nombre(x)+(x.titulo?'. '+x.titulo:'')+']\n'+x.t).join('\n\n');
g.ORION_DOC={segmenta,elige,nombre,responde,paraClaude};
})(globalThis);
