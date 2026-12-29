#!/bin/bash
# Descarga el motor de voz y el modelo, con versión fija y suma comprobada.
set -euo pipefail
V=1.12.20
B=https://github.com/k2-fsa/sherpa-onnx/releases/download
mkdir -p Voz/tmp Voz/Modelo
curl -fsSL "$B/v$V/sherpa-onnx-v$V-ios.tar.bz2" -o Voz/tmp/motor.tbz
curl -fsSL "$B/tts-models/vits-piper-es_ES-davefx-medium.tar.bz2" -o Voz/tmp/voz.tbz
curl -fsSL "https://raw.githubusercontent.com/k2-fsa/sherpa-onnx/v$V/swift-api-examples/SherpaOnnx.swift" -o Voz/SherpaOnnx.swift
curl -fsSL "$B/speaker-recongition-models/wespeaker_en_voxceleb_resnet34_LM.onnx" -o Voz/Modelo/quien.onnx
shasum -a 256 -c <<S
1afdc4175326411522c575b6774a62b8fd37201cdb8a9850af2faff459b9b145  Voz/tmp/motor.tbz
a3f6beb54a9cb893279f72978a22f807a4d9fc9c7848157b524d5cc7b7f58b22  Voz/tmp/voz.tbz
ee977592c45360c5bebc8424a6e8525d49d5a74583587d3664bae4228ca8615f  Voz/SherpaOnnx.swift
ce2c5db3fb2c438f1d58de35577c951bc27ea0d41ef74968de4a480a1a59e39b  Voz/Modelo/quien.onnx
S
tar xjf Voz/tmp/motor.tbz -C Voz/tmp
tar xjf Voz/tmp/voz.tbz -C Voz/tmp
rm -rf Voz/*.xcframework
mv Voz/tmp/build-ios/sherpa-onnx.xcframework Voz/
mv Voz/tmp/build-ios/ios-onnxruntime/1.17.1/onnxruntime.xcframework Voz/
M=Voz/tmp/vits-piper-es_ES-davefx-medium
mv "$M/es_ES-davefx-medium.onnx" Voz/Modelo/voz.onnx
mv "$M/tokens.txt" "$M/espeak-ng-data" Voz/Modelo/
rm -rf Voz/tmp
