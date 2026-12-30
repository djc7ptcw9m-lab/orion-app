/* Órdenes y avisos dichos en español: se resuelven en la página, sin consultar a Claude. Mismo código que la app */
(()=>{const O=window.ORION_ORDEN={};
O.orden=t=>{const s=llano(t).replace(/[^a-z0-9ñ ]/g,' ').replace(/\s+/g,' ').trim().replace(/^(por favor|oye|orion) /,'').replace(/ por favor$/,'');
 if(/^(apaga(r|me)?|oscurece|pon en negro) (la )?pantalla( en negro)?$|^pantalla (en negro|apagada)$|^(duermete|a dormir|modo noche|suspendete|suspende|suspension|(ponte |entra |pasa )?(en |a )?(modo )?(suspension|en suspension|reposo))$/.test(s))return'negro';
 if(/^(despierta(te)?|enciende(r)? (la )?pantalla|vuelve|(sal|salir) (de la suspension|del reposo|del modo (suspension|reposo)))$/.test(s))return'despierta';
 const m=s.match(/^(?:abre|abreme|muestra|muestrame|ensename|ver) (?:la |el |los |las |mi |mis |tu |tus )?(red neuronal|red|memoria|recuerdos|avisos|recordatorios|listas|actividad|ajustes|administrar|configuracion)$/);
 return m?{red:'red','red neuronal':'red',memoria:'mem',recuerdos:'mem',avisos:'rem',recordatorios:'rem',listas:'rem',actividad:'act',ajustes:'cfg',administrar:'cfg',configuracion:'cfg'}[m[1]]:''};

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

})();
