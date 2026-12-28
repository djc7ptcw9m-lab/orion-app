/* Detección de manos y malla del rostro fuera del hilo de la página, con MediaPipe de Google (Apache 2.0). Los fotogramas no salen de aquí: solo se devuelven coordenadas. */
importScripts('mp.js');
let mano = null, cara = null, carga = null;
const u = n => new URL(n, location.href).href, base = { wasmLoaderPath: u('mp-motor.js'), wasmBinaryPath: u('mp.wasm') };
const trae = async (n, que) => { const r = await fetch(n); if (!r.ok) throw new Error(que); return new Uint8Array(await r.arrayBuffer()) };
async function abre() {
  mano = await Vision.HandLandmarker.createFromOptions(base, {
    baseOptions: { modelAssetBuffer: await trae('mano.bin', 'No se ha descargado el modelo de manos'), delegate: 'CPU' }, runningMode: 'VIDEO', numHands: 2, minHandDetectionConfidence: .6, minHandPresenceConfidence: .6, minTrackingConfidence: .6 });
}
/* el rostro es solo presentación: si no carga, los gestos funcionan igual */
async function abreCara() {
  const F = Vision.FaceLandmarker, c = await F.createFromOptions(base, { baseOptions: { modelAssetBuffer: await trae('cara.bin', 'Sin malla del rostro'), delegate: 'CPU' }, runningMode: 'VIDEO', numFaces: 1 });
  const par = L => L.map(a => [a.start, a.end]), vistas = new Set, aristas = par(F.FACE_LANDMARKS_TESSELATION).filter(([a, b]) => { const k = Math.min(a, b) + '-' + Math.max(a, b); return !vistas.has(k) && vistas.add(k) });
  const rasgos = [...new Set([F.FACE_LANDMARKS_LIPS, F.FACE_LANDMARKS_LEFT_EYE, F.FACE_LANDMARKS_RIGHT_EYE, F.FACE_LANDMARKS_LEFT_EYEBROW, F.FACE_LANDMARKS_RIGHT_EYEBROW, F.FACE_LANDMARKS_LEFT_IRIS, F.FACE_LANDMARKS_RIGHT_IRIS].flatMap(par).flat())];
  postMessage({ malla: { aristas, rasgos, ovalo: par(F.FACE_LANDMARKS_FACE_OVAL).map(a => a[0]) } }); cara = c;
}
onmessage = async ({ data: d }) => {
  try {
    await (carga ??= abre()); if (d.abre) { postMessage({ listo: true }); return abreCara().catch(() => {}) }
    const t = performance.now(), r = mano.detectForVideo(d.foto, d.t); let c = null;
    if (d.cara && cara) { const l = cara.detectForVideo(d.foto, d.t).faceLandmarks?.[0]; if (l) { c = new Float32Array(478 * 3); l.forEach((p, i) => { c[i * 3] = p.x; c[i * 3 + 1] = p.y; c[i * 3 + 2] = p.z }) } }
    d.foto.close();
    postMessage({ manos: (r.landmarks || []).map(l => l.map(p => [p.x, p.y])), cara: c, t: d.t, ms: performance.now() - t }, c ? [c.buffer] : []);
  } catch (e) { d.foto?.close?.(); postMessage({ fallo: String(e?.message || e).slice(0, 160) }) }
};
