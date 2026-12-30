#!/bin/bash
# Compila ORION sin firmar y deja ORION.ipa. Sirve igual en GitHub Actions y en Codemagic.
set -euo pipefail
# En el proyecto completo la interfaz se genera; en el repositorio de la app ya viene hecha.
if [ ! -s Web/manos/mp.wasm ] && [ -f ../construir.py ]; then python3 ../construir.py; fi
./voz.sh
command -v xcodegen >/dev/null || brew install xcodegen
xcodegen generate
if ! xcodebuild -project Orion.xcodeproj -scheme Orion -configuration Release -sdk iphoneos \
  -destination 'generic/platform=iOS' -derivedDataPath build \
  CURRENT_PROJECT_VERSION="${1:-1}" CODE_SIGNING_ALLOWED=NO build > xcode.log 2>&1; then
  echo "=== ERRORES ==="
  grep -E "error:|Undefined symbol|ld: " xcode.log | sort -u | head -40 || tail -60 xcode.log
  exit 1
fi
A=build/Build/Products/Release-iphoneos/Orion.app
test -s "$A/Modelo/voz.onnx"
test -s "$A/Modelo/quien.onnx"
test -d "$A/Modelo/espeak-ng-data"
test -s "$A/Web/index.html"
test -s "$A/Web/app.js"
test -s "$A/Web/comun.js"
test -s "$A/Web/motor.js"
test -s "$A/Web/doc.js"
test -s "$A/Web/orden.js"
test -s "$A/Web/fuentes.js"
for f in obra.js gestos.js quien.js manos/worker.js manos/mp.js manos/mp-motor.js manos/mp.wasm manos/mano.bin libs/three.js; do test -s "$A/Web/$f"; done
/usr/libexec/PlistBuddy -c "Print :NSCameraUsageDescription" "$A/Info.plist" >/dev/null
grep -q PantallaIntent "$A/Metadata.appintents/extract.actionsdata"
grep -q EsperarIntent "$A/Metadata.appintents/extract.actionsdata"
grep -q EscucharIntent "$A/Metadata.appintents/extract.actionsdata"
test -d "$A/PlugIns/OrionWidgets.appex"
for f in qwen.js modelo/wllama.js modelo/base.wasm modelo/compat.wasm; do test -s "$A/Web/$f"; done
rm -rf Payload ORION.ipa
mkdir Payload
cp -R "$A" Payload/
zip -qry ORION.ipa Payload
ls -lh ORION.ipa
