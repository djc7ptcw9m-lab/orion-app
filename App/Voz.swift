import AVFoundation

struct Timbre {
    var ritmo = 1.0
    var tono = 0.92
    var robot = 0.35
}

/// La voz de ORION: Piper (davefx) dentro de la app, con los mismos efectos que la versión web.
/// Si el modelo no carga, usa la voz del sistema.
final class Voz: NSObject {
    static let compartida = Voz()

    var alNivel: ((Float) -> Void)?
    private(set) var hablando = false
    private(set) var usaPropia = false

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let varia = AVAudioUnitVarispeed()
    private let eq = AVAudioUnitEQ(numberOfBands: 3)
    private let sala = AVAudioUnitReverb()
    private let formato = AVAudioFormat(standardFormatWithSampleRate: 22050, channels: 1)!
    private let cola = DispatchQueue(label: "orion.voz", qos: .userInitiated)
    private let sistema = AVSpeechSynthesizer()

    private var piper: SherpaOnnxOfflineTtsWrapper?
    private var intentado = false
    private var montado = false

    private let cerrojo = NSLock()
    private var turno = 0
    private var pendientes = 0
    private var completo = false
    private var alTerminar: (() -> Void)?

    // MARK: Modelo

    private func cargar() -> SherpaOnnxOfflineTtsWrapper? {
        if intentado { return piper }
        intentado = true
        guard let base = Bundle.main.url(forResource: "Modelo", withExtension: nil) else { return nil }
        let modelo = base.appendingPathComponent("voz.onnx").path
        guard FileManager.default.fileExists(atPath: modelo) else { return nil }
        let vits = sherpaOnnxOfflineTtsVitsModelConfig(
            model: modelo,
            tokens: base.appendingPathComponent("tokens.txt").path,
            dataDir: base.appendingPathComponent("espeak-ng-data").path
        )
        var config = sherpaOnnxOfflineTtsConfig(model: sherpaOnnxOfflineTtsModelConfig(vits: vits, numThreads: 2))
        let w = SherpaOnnxOfflineTtsWrapper(config: &config)
        guard w.tts != nil else { return nil }
        piper = w
        usaPropia = true
        return w
    }

    func precalentar() { cola.async { _ = self.cargar() } }

    // MARK: Hablar

    /// Dice el texto y vuelve cuando termina. El micrófono debe estar cerrado antes de llamar.
    @MainActor
    func hablar(_ texto: String, timbre a: Timbre) async {
        callar()
        let frases = Self.frases(Self.limpio(texto))
        guard !frases.isEmpty else { return }
        do {
            let s = AVAudioSession.sharedInstance()
            try? s.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try? s.setActive(true)
        }
        guard montar(a) else { return }
        cerrojo.lock()
        turno += 1
        let mio = turno
        pendientes = 0
        completo = false
        cerrojo.unlock()
        hablando = true
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            alTerminar = { c.resume() }
            cola.async { [weak self] in
                guard let self else { return }
                guard let p = self.cargar() else {
                    DispatchQueue.main.async { self.respaldo(frases.joined(separator: " "), a, de: mio) }
                    return
                }
                let k = Float(a.robot)
                let tono = Float(a.tono)
                for f in frases {
                    guard self.vigente(mio) else { return }
                    let audio = p.generate(text: f, sid: 0, speed: Float(a.ritmo) / (1.06 * tono))
                    guard audio.audio != nil else { continue }
                    let s = Self.efectos(audio.samples, k: k, tono: tono)
                    if !s.isEmpty { self.encolar(s, de: mio) }
                }
                self.cerrojo.lock()
                if self.turno == mio { self.completo = true }
                let fin = self.turno == mio && self.pendientes == 0
                self.cerrojo.unlock()
                if fin { DispatchQueue.main.async { self.terminar(mio) } }
            }
        }
        if !hablando {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    func callar() {
        guard hablando else { return }
        sistema.stopSpeaking(at: .immediate)
        cerrojo.lock()
        let t = turno
        cerrojo.unlock()
        terminar(t)
    }

    private func vigente(_ t: Int) -> Bool {
        cerrojo.lock()
        defer { cerrojo.unlock() }
        return t == turno
    }

    private func montar(_ a: Timbre) -> Bool {
        if !montado {
            let nodos: [AVAudioNode] = [player, varia, eq, sala]
            nodos.forEach { engine.attach($0) }
            engine.connect(player, to: varia, format: formato)
            engine.connect(varia, to: eq, format: formato)
            engine.connect(eq, to: sala, format: formato)
            engine.connect(sala, to: engine.mainMixerNode, format: formato)
            montado = true
        }
        let bandas: [(AVAudioUnitEQFilterType, Float, Float)] = [(.highPass, 75, 0), (.lowShelf, 170, 2.5), (.parametric, 3300, 2.5)]
        for (b, d) in zip(eq.bands, bandas) {
            b.filterType = d.0
            b.frequency = d.1
            b.gain = d.2
            b.bandwidth = 1
            b.bypass = false
        }
        varia.rate = Float(a.tono)
        sala.loadFactoryPreset(.smallRoom)
        sala.wetDryMix = 3 + 9 * Float(a.robot)
        engine.mainMixerNode.removeTap(onBus: 0)
        engine.mainMixerNode.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] b, _ in
            guard let self, self.hablando, let p = b.floatChannelData?[0], b.frameLength > 0 else { return }
            var suma: Float = 0
            for i in 0..<Int(b.frameLength) { suma += p[i] * p[i] }
            let v = min(1, (suma / Float(b.frameLength)).squareRoot() * 4.5)
            DispatchQueue.main.async { if self.hablando { self.alNivel?(v) } }
        }
        engine.prepare()
        do { try engine.start() } catch { return false }
        return true
    }

    private func encolar(_ s: [Float], de id: Int) {
        guard let b = AVAudioPCMBuffer(pcmFormat: formato, frameCapacity: AVAudioFrameCount(s.count)), let canal = b.floatChannelData?[0] else { return }
        b.frameLength = AVAudioFrameCount(s.count)
        s.withUnsafeBufferPointer { canal.update(from: $0.baseAddress!, count: s.count) }
        cerrojo.lock()
        let sigue = id == turno
        if sigue { pendientes += 1 }
        cerrojo.unlock()
        guard sigue, engine.isRunning else {
            DispatchQueue.main.async { self.terminar(id) }
            return
        }
        player.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            guard let self else { return }
            self.cerrojo.lock()
            var fin = false
            if id == self.turno {
                self.pendientes -= 1
                fin = self.completo && self.pendientes <= 0
            }
            self.cerrojo.unlock()
            if fin { DispatchQueue.main.async { self.terminar(id) } }
        }
        if !player.isPlaying { player.play() }
    }

    private func terminar(_ id: Int) {
        cerrojo.lock()
        let mia = id == turno
        if mia { turno += 1 }
        cerrojo.unlock()
        guard mia else { return }
        hablando = false
        player.stop()
        engine.stop()
        alNivel?(0)
        let f = alTerminar
        alTerminar = nil
        f?()
    }

    // MARK: Respaldo con la voz del sistema

    private var turnoRespaldo = 0

    private func respaldo(_ t: String, _ a: Timbre, de id: Int) {
        guard vigente(id) else { return }
        turnoRespaldo = id
        let u = AVSpeechUtterance(string: t)
        let es = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "es-ES" }
        u.voice = es.first { $0.gender == .male } ?? es.first ?? AVSpeechSynthesisVoice(language: "es-ES")
        u.pitchMultiplier = Float(a.tono)
        sistema.delegate = self
        sistema.speak(u)
    }

    // MARK: Texto y efectos

    static func limpio(_ t: String) -> String {
        var s = t
        let cambios = [
            ("```[\\s\\S]*?```", " "),
            ("!?\\[([^\\]]*)\\]\\([^)]*\\)", "$1"),
            ("https?://\\S+", ""),
            ("(?m)^\\s*(#{1,6}|[-*•>])\\s+", ""),
            ("[*_`|]+", "")
        ]
        for (a, b) in cambios { s = s.replacingOccurrences(of: a, with: b, options: .regularExpression) }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func frases(_ t: String) -> [String] {
        var l: [String] = []
        t.enumerateSubstrings(in: t.startIndex..., options: [.bySentences, .localized]) { s, _, _, _ in
            let f = (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if f.rangeOfCharacter(from: .alphanumerics) != nil { l.append(f) }
        }
        return l
    }

    /// Dos dobles cortos, un peine con realimentación y una modulación en anillo. Mismos valores que `tune()` en la web.
    static func efectos(_ x: [Float], k: Float, tono: Float) -> [Float] {
        guard !x.isEmpty else { return [] }
        let fs: Float = 22050
        let silencio = Int(0.16 * fs * tono)
        let n = x.count + silencio
        let d1 = Int(0.011 * fs * tono)
        let g0 = 1 - 0.62 * k
        let g1 = 0.4 * k
        let g2 = 0.36 * k
        let g3 = 0.95 * k * k
        // Peine con realimentación: el timbre metálico.
        let dp = max(1, Int(0.0083 * fs * tono))
        let realim = 0.72 * k
        let g4 = 0.5 * k
        var peine = [Float](repeating: 0, count: dp)
        let w = 2 * Float.pi * 58 / (fs * tono)
        let lw = 2 * Float.pi * 0.35 / (fs * tono)
        var y = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let seco: Float = i < x.count ? x[i] : 0
            let a: Float = i >= d1 && i - d1 < x.count ? x[i - d1] : 0
            let pos = Float(i) - (0.018 + 0.0012 * sin(lw * Float(i))) * fs * tono
            var b: Float = 0
            if pos >= 0 {
                let j = Int(pos)
                if j + 1 < x.count {
                    let r = pos - Float(j)
                    b = x[j] * (1 - r) + x[j + 1] * r
                }
            }
            let anillo = seco * sin(w * Float(i))
            let eco = peine[i % dp]
            peine[i % dp] = seco + realim * eco
            let suma = g0 * seco + g1 * a + g2 * b + g3 * anillo + g4 * eco
            y[i] = tanh(suma * 0.9)
        }
        return y
    }
}

extension Voz: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        DispatchQueue.main.async { self.terminar(self.turnoRespaldo) }
    }
}
