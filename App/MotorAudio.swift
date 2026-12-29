import AudioToolbox
import AVFoundation
import Speech

/// El oído: micrófono y reconocimiento de voz. Solo funciona con la app a la vista.
final class MotorAudio: NSObject {
    var alOir: ((String) -> Void)?
    var alCallar: ((String) -> Void)?
    var alFallo: ((String) -> Void)?

    private(set) var enMarcha = false
    /// En pausa mientras ORION habla, para que no se oiga a sí mismo.
    var hablando = false
    var pausa: TimeInterval = 1.4
    var frases: [String] = []

    private let engine = AVAudioEngine()
    /// Últimos segundos oídos, a 16 kHz, para saber quién habla. Solo en memoria.
    private let anillo = Anillo()
    private var ultimaFrase: [Float] = []

    private let reconocedor = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
    private var peticion: SFSpeechAudioBufferRecognitionRequest?
    private var tarea: SFSpeechRecognitionTask?
    private let cerrojo = NSLock()
    private var pasada = 0
    private var ultimo = ""
    private var silencio: Timer?
    private var relevo: Timer?
    private var fallosSeguidos = 0

    override init() {
        super.init()
        let c = NotificationCenter.default
        c.addObserver(self, selector: #selector(interrupcion(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        c.addObserver(self, selector: #selector(cambioDeRuta), name: .AVAudioEngineConfigurationChange, object: engine)
    }

    static func pedirPermisos() async -> Bool {
        let micro = await AVAudioApplication.requestRecordPermission()
        let voz = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
        return micro && voz
    }

    // MARK: Encendido

    func arrancar() throws {
        let s = AVAudioSession.sharedInstance()
        try s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP, .mixWithOthers])
        try s.setActive(true)
        let entrada = engine.inputNode
        let formato = entrada.outputFormat(forBus: 0)
        guard formato.sampleRate > 0, formato.channelCount > 0 else { throw Fallo("El micrófono no está disponible ahora mismo.") }
        entrada.removeTap(onBus: 0)
        entrada.installTap(onBus: 0, bufferSize: 1024, format: formato) { [weak self] b, _ in
            guard let self, !self.hablando else { return }
            self.cerrojo.lock()
            self.peticion?.append(b)
            self.cerrojo.unlock()
            self.anillo.mete(b)
        }
        engine.prepare()
        try engine.start()
        enMarcha = true
        escuchar()
    }

    func parar() {
        guard enMarcha else { return }
        enMarcha = false
        guardaFrase()
        cortarPasada()
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    @objc private func interrupcion(_ n: Notification) {
        guard let v = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              AVAudioSession.InterruptionType(rawValue: v) == .ended else { return }
        DispatchQueue.main.async { self.reanudar() }
    }

    @objc private func cambioDeRuta() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.reanudar() }
    }

    private func reanudar() {
        guard enMarcha else { return }
        cortarPasada()
        engine.stop()
        do { try arrancar() } catch { alFallo?("He perdido el micrófono. Toca la esfera para recuperarlo.") }
    }

    // MARK: Oído

    /// El reconocimiento va por pasadas cortas para no toparse con los límites de iOS.
    func escuchar() {
        guard enMarcha, !hablando else { return }
        guardaFrase()
        anillo.vacia()
        cortarPasada()
        guard let reconocedor, reconocedor.isAvailable else {
            relevo = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { [weak self] _ in self?.escuchar() }
            return
        }
        pasada += 1
        let mia = pasada
        let r = SFSpeechAudioBufferRecognitionRequest()
        r.shouldReportPartialResults = true
        r.taskHint = .dictation
        r.contextualStrings = frases
        if reconocedor.supportsOnDeviceRecognition { r.requiresOnDeviceRecognition = true }
        cerrojo.lock()
        peticion = r
        cerrojo.unlock()
        tarea = reconocedor.recognitionTask(with: r) { [weak self] res, err in
            let texto = res?.bestTranscription.formattedString
            let final = res?.isFinal ?? false
            DispatchQueue.main.async { self?.recibe(texto, final: final, error: err != nil, de: mia) }
        }
        relevo = Timer.scheduledTimer(withTimeInterval: 50, repeats: false) { [weak self] _ in
            guard let self, self.ultimo.isEmpty else { return }
            self.escuchar()
        }
    }

    private func recibe(_ texto: String?, final: Bool, error: Bool, de id: Int) {
        guard id == pasada else { return }
        if let texto, !texto.isEmpty, texto != ultimo {
            fallosSeguidos = 0
            ultimo = texto
            alOir?(texto)
            silencio?.invalidate()
            silencio = Timer.scheduledTimer(withTimeInterval: pausa, repeats: false) { [weak self] _ in self?.cerrarFrase() }
        }
        if final { cerrarFrase(); return }
        if error {
            if !ultimo.isEmpty { cerrarFrase(); return }
            fallosSeguidos += 1
            cortarPasada()
            let espera = min(8, 0.4 * Double(fallosSeguidos))
            relevo = Timer.scheduledTimer(withTimeInterval: espera, repeats: false) { [weak self] _ in self?.escuchar() }
        }
    }

    private func cerrarFrase() {
        let t = ultimo
        cortarPasada()
        if t.isEmpty { escuchar() } else { alCallar?(t) }
    }

    func cortarPasada() {
        pasada += 1
        ultimo = ""
        silencio?.invalidate()
        relevo?.invalidate()
        cerrojo.lock()
        peticion?.endAudio()
        peticion = nil
        cerrojo.unlock()
        tarea?.cancel()
        tarea = nil
    }

    private func guardaFrase() {
        let x = anillo.todo()
        if x.count > 4800 { ultimaFrase = x }
    }

    /// Lo último que se ha oído. Se entrega una vez.
    func frase() -> [Float] {
        let x = anillo.todo()
        let r = ultimaFrase.isEmpty || x.count > ultimaFrase.count ? x : ultimaFrase
        ultimaFrase = []
        return r
    }

    func timbre() { AudioServicesPlaySystemSound(1113) }
}
