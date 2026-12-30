// Texto en español -> números de fonema del modelo Piper
import ESpeak from './espeak-ng.js';
let motor;
export const preparar = datos => motor ??= ESpeak({ getPreloadedPackage: () => datos.buffer.slice(datos.byteOffset, datos.byteOffset + datos.byteLength) }).then(m => { const w = new m.eSpeakNGWorker(); w.set_voice('es'); return { m, w } });
async function phonemize(t) { const { m, w } = await motor, f = 'f' + Math.random().toString(36).slice(2); w.synth_ipa_(t, f); const r = m.FS.readFile(f, { encoding: 'utf8' }); m.FS.unlink(f); return r.split('\n').map(x => x.trim()).filter(Boolean) }
const limpiar = t => t.replace(/[«»“”"()\[\]—–]/g, m => /[—–]/.test(m) ? ', ' : ' ')
  .replace(/(\d)\s*°\s*C?/g, '$1 grados').replace(/(\d)\s*%/g, '$1 por ciento').replace(/(\d)\s*€/g, '$1 euros')
  .replace(/\b(\d{1,2}):(\d{2})\b/g, (_, h, m) => m === '00' ? h : h + ' y ' + (+m)).replace(/km\/h/g, 'kilómetros por hora')
  .replace(/[*_#`~|<>]/g, ' ').replace(/\s+/g, ' ').trim();
export function frases(t) {
  const l = limpiar(t).match(/[^.!?…]+(?:[.](?=\d)[^.!?…]+)*[.!?…]*/g) || [], o = [];
  for (let f of l) { f = f.trim(); if (!/[\p{L}\p{N}]/u.test(f)) continue;
    while (f.length > 190) { let k = f.lastIndexOf(',', 190); if (k < 60) k = f.lastIndexOf(' ', 190); if (k < 1) k = 190; o.push(f.slice(0, k + 1).trim()); f = f.slice(k + 1).trim() } if (f) o.push(f) }
  return o;
}
export async function ids(f, mapa) {
  let s = '';
  for (const p of f.match(/[^,;:.!?¡¿…]+|[,;:.!?¡¿…]+/g) || []) {
    if (/^[,;:.!?¡¿…]/.test(p)) { const c = p.replace(/[¡¿]/g, '').replace('…', '.')[0]; if (c) s = s.trimEnd() + c + ' '; continue }
    if (/[\p{L}\p{N}]/u.test(p)) s += (await phonemize(p.trim())).join(' ').replace(/\([a-z-]+\)|_/g, '') + ' ';
  }
  s = s.trim(); if (!/[.!?]$/.test(s)) s = s.replace(/[,;:]$/, '') + '.';
  const o = [1, 0]; for (const c of s.normalize('NFD').replace(/c\u0327/g, 'ç')) { const v = mapa[c]; if (v) o.push(v[0], 0) } o.push(2);
  return { ids: o, fonemas: s };
}
