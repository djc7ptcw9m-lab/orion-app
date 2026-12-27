# ORION

Asistente personal con voz para iPhone y iPad. Se compila en GitHub Actions y se instala sin firmar previamente.

- No contiene claves ni datos personales. Todo lo que aprende se guarda solo en el dispositivo.
- Responde con el modelo de Apple del dispositivo, sin conexión. A Claude solo acude si se le pide o si hacen falta datos de hoy, a través de la app Atajos y con el plan de cada usuario.
- La voz se genera dentro del dispositivo.

## Atajos

- **Preguntar a ORION** aparece solo en la app Atajos y en Siri.
- **ORION Claude**, opcional: «Preguntar a Claude» con «Entrada del atajo».

## Interfaz

`web-fuente/index.html` es la versión web. `python3 web-fuente/adaptar.py` genera `Web/index.html`.

## Licencias

Código bajo GPL-3.0-or-later, porque la app incluye [eSpeak NG](https://github.com/espeak-ng/espeak-ng) (GPL-3.0-or-later). También usa [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache-2.0), [ONNX Runtime](https://github.com/microsoft/onnxruntime) (MIT) y la voz [davefx](https://github.com/NabuCasa/voice-datasets) (CC0). La lectura de PDF usa [PDF.js](https://github.com/mozilla/pdf.js) (Apache-2.0) y la letra es Saira (OFL).
