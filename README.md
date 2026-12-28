# ORION

Asistente personal con voz para iPhone y iPad. Se compila en Codemagic con `codemagic.yaml`, con Xcode 27 o posterior, y se instala sin firmar previamente.

- No contiene claves ni datos personales. Todo lo que aprende se guarda solo en el dispositivo.
- Responde con el modelo de Apple del dispositivo, sin conexión. Las noticias, el tiempo y Wikipedia los lee de fuentes públicas (`App/Red.swift`, `Web/fuentes.js`). A Claude solo acude si se le pide o para otras búsquedas, a través de la app Atajos y con el plan de cada usuario.
- La voz se genera dentro del dispositivo.

## Atajos

- **Preguntar a ORION** aparece solo en la app Atajos y en Siri.
- **ORION Claude**, opcional: «Preguntar a Claude» con «Entrada del atajo».

## Gestos y pantalla externa, en pruebas

Los gestos se leen con [MediaPipe](https://github.com/google-ai-edge/mediapipe) (Apache-2.0) dentro del dispositivo; de la cámara solo se usan coordenadas. La página abre la cámara y, si no puede, lo hace `App/Camara.swift`. La pantalla externa (`App/PantallaExterna.swift`) usa `UISceneAccessory` de iOS 27 y funciona con la duplicación de pantalla. Los resultados en pantalla llevan sus bibliotecas en `Web/libs`, con sus licencias.

## Memoria común

Varios equipos pueden ser un mismo ORION. Cada uno escribe solo su archivo, cifrado con AES-GCM, en una carpeta que elige la persona (`App/Nube.swift`), y lee los de los demás. La unión de cambios está en `Web/comun.js`. La vinculación por wifi usa claves de un solo uso y un código de seis cifras (`App/Enlace.swift`).

## Interfaz

`web-fuente/index.html` es la versión web. `python3 web-fuente/adaptar.py` genera `Web/index.html`.

## Licencias

Código bajo GPL-3.0-or-later, porque la app incluye [eSpeak NG](https://github.com/espeak-ng/espeak-ng) (GPL-3.0-or-later). También usa [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache-2.0), [ONNX Runtime](https://github.com/microsoft/onnxruntime) (MIT) y la voz [davefx](https://github.com/NabuCasa/voice-datasets) (CC0). La lectura de PDF usa [PDF.js](https://github.com/mozilla/pdf.js) (Apache-2.0) y la letra es Saira (OFL).
