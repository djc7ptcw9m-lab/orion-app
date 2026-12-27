# ORION

Asistente personal con voz para iPhone y iPad. Se compila en GitHub Actions y se instala sin firmar previamente.

- No contiene claves ni datos personales. Todo lo que aprende se guarda solo en el dispositivo.
- Claude responde a través de la acción «Preguntar a Claude» de la app Atajos, con el plan de cada usuario.
- La voz se genera dentro del dispositivo.

## Atajos

1. **ORION**: Dictar texto → Preparar pregunta (ORION) → Preguntar a Claude → Responder con la voz de ORION.
2. **ORION Claude** (para preguntar dentro de la app): Recibir texto → Preguntar a Claude → Responder con la voz de ORION.

## Licencias

Código bajo GPL-3.0-or-later, porque la app incluye [eSpeak NG](https://github.com/espeak-ng/espeak-ng) (GPL-3.0-or-later). También usa [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache-2.0), [ONNX Runtime](https://github.com/microsoft/onnxruntime) (MIT) y la voz [davefx](https://github.com/NabuCasa/voice-datasets) (CC0).
