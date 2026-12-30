/* Huella de voz fuera del hilo de la página. Modelo ResNet34 de WeSpeaker (Apache 2.0) entrenado con VoxCeleb (CC BY 4.0).
   Las características son las de Kaldi, iguales que en la app, para que un registro sirva en todas las versiones. El audio no sale de aquí. */
import * as ort from '../voz/ort.js';
const F = 16000, L = 400, S = 160, N = 512, B = 80;
const mel = f => 1127 * Math.log(1 + f / 700), VEN = Float64Array.from({ length: L }, (_, i) => Math.pow(.5 - .5 * Math.cos(2 * Math.PI * i / (L - 1)), .85));
const BAN = (() => { const a = mel(20), d = (mel(F / 2 - 400) - a) / (B + 1), o = []; for (let b = 0; b < B; b++) { const i = a + b * d, c = i + d, f = c + d, w = []; let p = -1; for (let k = 0; k < N / 2; k++) { const m = mel(k * F / N); if (m > i && m < f) { if (p < 0) p = k; w.push(m <= c ? (m - i) / (c - i) : (f - m) / (f - c)) } } o.push([p, w]) } return o })();
const COS = Float64Array.from({ length: N / 2 }, (_, i) => Math.cos(2 * Math.PI * i / N)), SEN = Float64Array.from({ length: N / 2 }, (_, i) => -Math.sin(2 * Math.PI * i / N));
function fft(r, m) {
  for (let i = 1, j = 0; i < N; i++) { let b = N >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) { let t = r[i]; r[i] = r[j]; r[j] = t; t = m[i]; m[i] = m[j]; m[j] = t } }
  for (let l = 2; l <= N; l <<= 1) { const h = l >> 1, e = N / l; for (let i = 0; i < N; i += l) for (let k = 0; k < h; k++) { const c = COS[k * e], s = SEN[k * e], x = r[i + k + h] * c - m[i + k + h] * s, y = r[i + k + h] * s + m[i + k + h] * c; r[i + k + h] = r[i + k] - x; m[i + k + h] = m[i + k] - y; r[i + k] += x; m[i + k] += y } }
}
export function rasgos(x) {
  const T = Math.floor((x.length + S / 2) / S), o = new Float32Array(T * B), r = new Float64Array(N), m = new Float64Array(N), v = new Float64Array(L), n = x.length;
  for (let t = 0; t < T; t++) {
    const a = Math.floor(S * (t + .5) - L / 2); let u = 0;
    for (let i = 0; i < L; i++) { let j = a + i; while (j < 0 || j >= n) j = j < 0 ? -j - 1 : 2 * n - 1 - j; v[i] = x[j] * 32768; u += v[i] } u /= L; for (let i = 0; i < L; i++) v[i] -= u;
    for (let i = L - 1; i > 0; i--) v[i] -= .97 * v[i - 1]; v[0] -= .97 * v[0]; r.fill(0); m.fill(0); for (let i = 0; i < L; i++) r[i] = v[i] * VEN[i]; fft(r, m);
    for (let b = 0; b < B; b++) { const [p, w] = BAN[b]; let e = 0; for (let k = 0; k < w.length; k++) e += w[k] * (r[p + k] * r[p + k] + m[p + k] * m[p + k]); o[t * B + b] = Math.log(Math.max(e, 1.1920928955078125e-7)) }
  }
  for (let b = 0; b < B; b++) { let u = 0; for (let t = 0; t < T; t++) u += o[t * B + b]; u /= T; for (let t = 0; t < T; t++) o[t * B + b] -= u }
  return { o, T };
}
let sesion;
const abre = async () => { const f = n => fetch(new URL(n, import.meta.url)).then(r => { if (!r.ok) throw new Error('descarga ' + r.status); return r.arrayBuffer() }), [m, w] = await Promise.all([f('modelo.bin'), f('../voz/ort.wasm')]);
  ort.env.wasm.numThreads = 1; ort.env.wasm.wasmBinary = w; ort.env.wasm.wasmPaths = { mjs: new URL('../voz/ort-motor.js', import.meta.url).href }; return ort.InferenceSession.create(new Uint8Array(m), { executionProviders: ['wasm'] }) };
onmessage = async ({ data: d }) => {
  try {
    const s = await (sesion ??= abre()); if (!d.pcm) return postMessage({ id: d.id, listo: true });
    const { o, T } = rasgos(d.pcm), r = await s.run({ feats: new ort.Tensor('float32', o, [1, T, B]) }), v = Float32Array.from(Object.values(r)[0].data), q = Math.hypot(...v); for (let i = 0; i < v.length; i++) v[i] /= q; postMessage({ id: d.id, v }, [v.buffer]);
  } catch (e) { if (!(await Promise.resolve(sesion).catch(() => null))) sesion = null; postMessage({ id: d.id, fallo: String(e?.message || e).slice(0, 120) }) }
};
