import AVFoundation
import Foundation

/// Guarda los últimos doce segundos del micrófono a 16 kHz. Lo escribe el hilo de audio.
final class Anillo {
    private var x: [Float] = []
    private let cerrojo = NSLock()

    func mete(_ b: AVAudioPCMBuffer) {
        guard let c = b.floatChannelData?[0], b.frameLength > 0, b.format.sampleRate > 0 else { return }
        let n = Int(b.frameLength)
        let paso = b.format.sampleRate / 16000
        let m = Int(Double(n) / paso)
        var o = [Float](repeating: 0, count: m)
        for i in 0..<m {
            let a = min(n - 1, Int(Double(i) * paso))
            let z = min(n, max(a + 1, Int(Double(i + 1) * paso)))
            var s: Float = 0
            for j in a..<z { s += c[j] }
            o[i] = s / Float(z - a)
        }
        cerrojo.lock()
        x.append(contentsOf: o)
        if x.count > 192_000 { x.removeFirst(x.count - 192_000) }
        cerrojo.unlock()
    }

    func todo() -> [Float] {
        cerrojo.lock()
        defer { cerrojo.unlock() }
        return x
    }

    func vacia() {
        cerrojo.lock()
        x.removeAll(keepingCapacity: true)
        cerrojo.unlock()
    }
}

/// Huella de voz en el dispositivo, con el mismo modelo y las mismas características que `recursos/quien/worker.js`:
/// un registro hecho en una versión sirve en las demás. El audio no se guarda.
final class Quien {
    static let compartido = Quien()
    private let cola = DispatchQueue(label: "orion.quien", qos: .userInitiated)
    private var motor: SherpaOnnxSpeakerEmbeddingExtractorWrapper?

    /// Devuelve {"d": segundos con voz, "v": 256 valores en base64}. Sin «v» si la frase es demasiado corta.
    func huella(_ x: [Float]) async throws -> String {
        let voz = Self.voz(x)
        let d = Double(voz.count) / 16000
        guard voz.count >= 9600 else { return "{\"d\":\(d)}" }
        let v: [Float] = try await withCheckedThrowingContinuation { k in
            cola.async {
                do { k.resume(returning: try self.calcula(voz)) } catch { k.resume(throwing: error) }
            }
        }
        let b = v.withUnsafeBytes { Data($0) }.base64EncodedString()
        return "{\"d\":\(d),\"v\":\"\(b)\"}"
    }

    private func calcula(_ x: [Float]) throws -> [Float] {
        if motor == nil {
            guard let u = Bundle.main.url(forResource: "Modelo", withExtension: nil)?.appendingPathComponent("quien.onnx"), FileManager.default.fileExists(atPath: u.path) else {
                throw Fallo("dispositivo|Falta el modelo de reconocimiento de voz.")
            }
            var c = sherpaOnnxSpeakerEmbeddingExtractorConfig(model: u.path, numThreads: 2)
            let m = SherpaOnnxSpeakerEmbeddingExtractorWrapper(config: &c)
            guard m.impl != nil else { throw Fallo("dispositivo|No se ha podido cargar el modelo de reconocimiento de voz.") }
            motor = m
        }
        guard let motor else { return [] }
        let s = motor.createStream()
        s.acceptWaveform(samples: x)
        s.inputFinished()
        let v = motor.compute(stream: s)
        guard v.count == 256 else { throw Fallo("dispositivo|No se ha podido analizar la voz.") }
        return v
    }

    /// Solo los tramos con voz, como en `quien.js`.
    private static func voz(_ x: [Float]) -> [Float] {
        let paso = 1600
        guard x.count >= paso else { return [] }
        let t = stride(from: 0, to: x.count, by: paso).map { Array(x[$0..<min(x.count, $0 + paso)]) }
        let r = t.map { sqrt($0.reduce(0) { $0 + $1 * $1 } / Float($0.count)) }
        let o = r.sorted()
        let u = max(0.006, min(o[o.count / 5] * 2.5, (o.last ?? 0) * 0.35))
        var s: [Float] = []
        for i in t.indices where r[i] > u || (i > 0 && r[i - 1] > u) || (i + 1 < t.count && r[i + 1] > u) { s += t[i] }
        return s.count > 160_000 ? Array(s.suffix(160_000)) : s
    }

    /// Escucha una frase para el registro: empieza al oír voz y acaba tras un segundo de silencio.
    @MainActor
    func graba() async throws -> String {
        let sesion = AVAudioSession.sharedInstance()
        try sesion.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try sesion.setActive(true)
        let e = AVAudioEngine()
        let f = e.inputNode.outputFormat(forBus: 0)
        guard f.sampleRate > 0, f.channelCount > 0 else { throw Fallo("dispositivo|El micrófono no está disponible.") }
        let a = Anillo()
        e.inputNode.installTap(onBus: 0, bufferSize: 1024, format: f) { b, _ in a.mete(b) }
        e.prepare()
        try e.start()
        defer {
            e.inputNode.removeTap(onBus: 0)
            e.stop()
            try? sesion.setActive(false, options: .notifyOthersOnDeactivation)
        }
        var hubo = false
        for _ in 0..<110 {
            try await Task.sleep(for: .milliseconds(100))
            let x = a.todo()
            let r = stride(from: 0, to: max(0, x.count - 1600), by: 1600).map { i in sqrt(x[i..<i + 1600].reduce(0) { $0 + $1 * $1 } / 1600) }
            guard r.count > 3 else { continue }
            let u = max(0.008, min(0.05, r.sorted()[r.count / 7] * 3))
            if r.contains(where: { $0 > u }) { hubo = true }
            if hubo, r.count > 12, !r.suffix(11).contains(where: { $0 > u }) { break }
        }
        let x = a.todo()
        return try await huella(x)
    }
}
