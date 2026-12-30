/* Archivos cifrados de la memoria común, con el mismo formato que la app: «ORN1» y AES-GCM de un JSON comprimido */
window.ORION_NUBE=(()=>{const L='0123456789ABCDEFGHJKMNPQRSTVWXYZ',T=t=>new TextEncoder().encode(t);
const pasa=async(d,f)=>new Uint8Array(await new Response(new Blob([d]).stream().pipeThrough(f)).arrayBuffer());
return{async abre(codigo){const c=[...codigo.toUpperCase()].map(x=>x==='O'?'0':x==='I'||x==='L'?'1':x).filter(x=>L.includes(x));
 if(c.length!==25||L[c.slice(0,24).reduce((n,x,i)=>n+L.indexOf(x)*(i+1),0)%31]!==c[24])throw new Error('El código no es correcto. Revisa las letras.');
 const b=await crypto.subtle.importKey('raw',T(c.slice(0,24).join('')),'HKDF',false,['deriveBits']),k=(i,n)=>crypto.subtle.deriveBits({name:'HKDF',hash:'SHA-256',salt:T('orion-memoria-1'),info:T(i)},b,n*8),
 clave=await crypto.subtle.importKey('raw',await k('datos',32),'AES-GCM',false,['encrypt','decrypt']),id=[...new Uint8Array(await k('id',6))].map(x=>x.toString(16).padStart(2,'0')).join('');
 const ad=n=>T(id+'/'+n);
 return{id,sala:btoa(String.fromCharCode(...new Uint8Array(await k('sala',32)))),carpeta:'ORION-'+id,
  async lee(nombre,buf){const d=new Uint8Array(buf);if(new TextDecoder().decode(d.subarray(0,4))!=='ORN1')throw new Error('El archivo no es de ORION.');
   /* al copiarlo, Archivos puede añadir un número al nombre, y el nombre forma parte del sello */
   for(const n of new Set([nombre,nombre.replace(/[ -]?\(?\d{1,2}\)?(?=\.orion$)/,'')]))try{const z=await crypto.subtle.decrypt({name:'AES-GCM',iv:d.subarray(4,16),additionalData:ad(n)},clave,d.subarray(16));return new TextDecoder().decode(await pasa(z,new DecompressionStream('deflate-raw')))}catch{}
   throw new Error('No se puede abrir con ese código.')},
  async sella(nombre,texto){const iv=crypto.getRandomValues(new Uint8Array(12)),z=await crypto.subtle.encrypt({name:'AES-GCM',iv,additionalData:ad(nombre)},clave,await pasa(T(texto),new CompressionStream('deflate-raw')));const o=new Uint8Array(16+z.byteLength);o.set(T('ORN1'));o.set(iv,4);o.set(new Uint8Array(z),16);return o}}}}})();
