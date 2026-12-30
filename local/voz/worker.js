// Voz propia: genera el audio en el dispositivo, fuera del hilo de la página
import * as ort from './ort.js';
import { frases, ids, preparar } from './texto.js';
const TAM = {"voz.bin": 31923238, "ort.wasm": 11246032, "espeak-ng.bin": 875572}, TOTAL = Object.values(TAM).reduce((a, b) => a + b), V = 'v1:';
let hecho = 0, sesion, mapa, turno = 0, carga;
const abrir = () => new Promise(r => { try { const q = indexedDB.open('voz', 1); q.onupgradeneeded = () => q.result.createObjectStore('f'); q.onsuccess = () => r(q.result); q.onerror = q.onblocked = () => r(null) } catch { r(null) } });
const pedir = q => new Promise(r => { q.onsuccess = () => r(q.result); q.onerror = () => r(null) });
const avance = n => { hecho += n; postMessage({ avance: Math.min(1, hecho / TOTAL) }) };
async function traer(db, n) {
  if (db) try { const v = await pedir(db.transaction('f').objectStore('f').get(V + n)); if (v?.byteLength === TAM[n]) { avance(TAM[n]); return new Uint8Array(v) } } catch {}
  const r = await fetch(new URL(n, import.meta.url)); if (!r.ok) throw new Error('descarga ' + r.status);
  const o = new Uint8Array(TAM[n]), l = r.body.getReader(); let k = 0;
  for (;;) { const { done, value } = await l.read(); if (done) break; o.set(value, k); k += value.length; avance(value.length) }
  if (k !== TAM[n]) throw new Error('descarga incompleta');
  if (db) try { db.transaction('f', 'readwrite').objectStore('f').put(o.buffer.slice(0), V + n) } catch {}
  return o;
}
async function cargar() {
  const db = await abrir(), [voz, wasm, datos, m] = await Promise.all([traer(db, 'voz.bin'), traer(db, 'ort.wasm'), traer(db, 'espeak-ng.bin'), fetch(new URL('mapa.json', import.meta.url)).then(r => r.json())]);
  mapa = m; ort.env.wasm.numThreads = 1; ort.env.wasm.wasmBinary = wasm.buffer; ort.env.wasm.wasmPaths = { mjs: new URL('ort-motor.js', import.meta.url).href };
  await preparar(datos); sesion = await ort.InferenceSession.create(voz, { executionProviders: ['wasm'] });
}
async function decir({ id, texto, largo }) {
  for (const f of frases(texto)) {
    if (id !== turno) return; const { ids: v } = await ids(f, mapa);
    const r = await sesion.run({ input: new ort.Tensor('int64', BigInt64Array.from(v, BigInt), [1, v.length]), input_lengths: new ort.Tensor('int64', BigInt64Array.of(BigInt(v.length)), [1]), scales: new ort.Tensor('float32', Float32Array.of(.55, largo, .7), [3]) });
    const pcm = new Float32Array(Object.values(r)[0].data); await new Promise(s => setTimeout(s)); if (id !== turno) return; postMessage({ id, pcm }, [pcm.buffer]);
  }
  postMessage({ id, fin: true });
}
onmessage = async ({ data: d }) => {
  if (d.id) turno = d.id; if (d.callar) return;
  try { await (carga ??= cargar()); if (d.cargar) postMessage({ listo: true }); else if (d.id === turno) await decir(d) }
  catch (e) { carga = sesion ? carga : null; hecho = 0; postMessage({ id: d.id, fallo: String(e?.message || e).slice(0, 80) }) }
};
