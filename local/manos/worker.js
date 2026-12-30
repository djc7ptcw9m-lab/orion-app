/* Detección de manos fuera del hilo de la página, con MediaPipe de Google (Apache 2.0). Los fotogramas no salen de aquí: solo se devuelven coordenadas. */
importScripts('mp.js');
let mano = null, carga = null;
const u = n => new URL(n, location.href).href, base = { wasmLoaderPath: u('mp-motor.js'), wasmBinaryPath: u('mp.wasm') };
const trae = async (n, que) => { const r = await fetch(n); if (!r.ok) throw new Error(que); return new Uint8Array(await r.arrayBuffer()) };
async function abre() {
  mano = await Vision.HandLandmarker.createFromOptions(base, {
    baseOptions: { modelAssetBuffer: await trae('mano.bin', 'No se ha descargado el modelo de manos'), delegate: 'CPU' }, runningMode: 'VIDEO', numHands: 2, minHandDetectionConfidence: .6, minHandPresenceConfidence: .6, minTrackingConfidence: .6 });
}
onmessage = async ({ data: d }) => {
  try {
    await (carga ??= abre()); if (d.abre) return postMessage({ listo: true });
    const t = performance.now(), r = mano.detectForVideo(d.foto, d.t);
    d.foto.close();
    postMessage({ manos: (r.landmarks || []).map(l => l.map(p => [p.x, p.y])), t: d.t, ms: performance.now() - t });
  } catch (e) { d.foto?.close?.(); postMessage({ fallo: String(e?.message || e).slice(0, 160) }) }
};
