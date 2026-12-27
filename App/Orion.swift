import Combine
import LocalAuthentication
import SwiftUI
import UIKit

/// Une oído, voz, memoria y esfera. Claude responde a través de Atajos, con el plan del dueño.
@MainActor
final class Orion: ObservableObject {
    static let compartido = Orion()
    /// Atajo de dos pasos que se usa al preguntar desde dentro de la app.
    static let atajo = "ORION Claude"

    let almacen = Almacen()
    lazy var escena: Escena = nuevaEscena()
    private let motor = MotorAudio()
    private let voz = Voz.compartida

    @Published var escuchando = false
    @Published var ocupado = false
    @Published var controles = true
    @Published var abierto = false

    private var hayEscena = false
    private var pregunta = ""
    private var atentoHasta = Date.distantPast
    private var despertado = false
    private var arrancando = false
    private var identificando = false
    private var salida: Date?
    private var bolsa = Set<AnyCancellable>()

    private init() {
        motor.alOir = { [weak self] t in self?.oye(t) }
        motor.alCallar = { [weak self] t in self?.fraseCompleta(t) }
        motor.alFallo = { [weak self] t in
            self?.escuchando = false
            self?.escena.aviso(t)
        }
        voz.alNivel = { [weak self] v in self?.enEscena { $0.nivel(v) } }
        almacen.$ajustes.sink { [weak self] a in
            self?.motor.pausa = a.pausa
            self?.motor.frases = [a.nombre, "Hola \(a.nombre)"]
        }.store(in: &bolsa)
        voz.precalentar()
    }

    private func nuevaEscena() -> Escena {
        let e = Escena()
        e.alTocar = { [weak self] en in
            guard let self else { return }
            if en == "esfera" { self.tocarEsfera() } else if en == "fuera" { withAnimation { self.controles.toggle() } }
        }
        hayEscena = true
        return e
    }

    /// Desde un atajo la app trabaja sin pantalla: no se crea la esfera solo para eso.
    private func enEscena(_ f: (Escena) -> Void) { if hayEscena { f(escena) } }

    // MARK: Atajos

    func preparar(_ t: String) -> String {
        pregunta = t.trimmingCharacters(in: .whitespacesAndNewlines)
        voz.callar()
        enEscena { $0.estado("think") }
        return Puente(almacen: almacen).encargo(pregunta)
    }

    func llega(_ r: String) async {
        let t = r.trimmingCharacters(in: .whitespacesAndNewlines)
        ocupado = false
        guard !t.isEmpty else {
            enEscena { $0.estado("idle") }
            await decir("No he recibido respuesta de Claude.")
            return
        }
        almacen.turnos.append(Turno(pregunta: pregunta.isEmpty ? "Sin pregunta" : pregunta, respuesta: t))
        let p = pregunta
        pregunta = ""
        enEscena { $0.texto(p, t) }
        await decir(t)
        if escuchando { atento() }
    }

    /// Regreso desde Atajos tras preguntar dentro de la app.
    func vuelve(_ u: URL) {
        guard u.scheme == "orion", u.host == "fallo", ocupado else { return }
        ocupado = false
        escena.estado("idle")
        escena.aviso("Claude no ha respondido. Comprueba que tienes el atajo «\(Self.atajo)».")
        motor.escuchar()
    }

    // MARK: Entrada

    func desbloquear() async {
        guard !abierto, !identificando else { return }
        guard almacen.ajustes.pedirCara else { abre(); return }
        identificando = true
        let bien = await identificar("Abrir ORION")
        identificando = false
        if bien { abre() }
    }

    private func abre() {
        abierto = true
        escena.aviso("Toca la esfera y habla.")
        if almacen.ajustes.escucharAlAbrir { Task { await encender() } }
    }

    func cambia(_ f: ScenePhase) {
        if f == .background {
            salida = Date()
            if escuchando { apagar() }
        } else if f == .active, let s = salida {
            salida = nil
            if almacen.ajustes.pedirCara, Date().timeIntervalSince(s) > 300 {
                abierto = false
                Task { await desbloquear() }
            }
        }
    }

    func identificar(_ motivo: String) async -> Bool {
        let c = LAContext()
        var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { return false }
        return (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: motivo)) ?? false
    }

    // MARK: Escucha

    func encender() async {
        guard !escuchando, !arrancando else { return }
        arrancando = true
        defer { arrancando = false }
        guard await MotorAudio.pedirPermisos() else {
            escena.aviso("Necesito el micrófono y el reconocimiento de voz. Se activan en Ajustes del sistema.")
            return
        }
        do {
            try motor.arrancar()
            escuchando = true
            UIApplication.shared.isIdleTimerDisabled = almacen.ajustes.pantallaEncendida
        } catch {
            escena.aviso(error.localizedDescription)
        }
    }

    func apagar() {
        motor.parar()
        escuchando = false
        despertado = false
        UIApplication.shared.isIdleTimerDisabled = false
        if !ocupado { escena.estado("idle") }
    }

    func tocarEsfera() {
        if voz.hablando {
            voz.callar()
            return
        }
        guard !ocupado else { return }
        Task {
            if !escuchando { await encender() }
            if escuchando { atento() }
        }
    }

    func atento() {
        atentoHasta = Date().addingTimeInterval(max(8, almacen.ajustes.atencion))
        escena.estado("listen")
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        let limite = atentoHasta
        Task {
            try? await Task.sleep(nanoseconds: UInt64(max(0, limite.timeIntervalSinceNow) * 1_000_000_000) + 200_000_000)
            if atentoHasta == limite, !ocupado, !despertado, !voz.hablando { escena.estado("idle") }
        }
    }

    /// Lo que se ha dicho después de la última vez que se oye el nombre; nil si no aparece.
    private func trasElNombre(_ t: String) -> String? {
        guard let r = t.range(of: almacen.ajustes.nombre, options: [.backwards, .caseInsensitive, .diacriticInsensitive]) else { return nil }
        return t[r.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: " ,.;:¿?¡!"))
    }

    private func oye(_ t: String) {
        guard !ocupado else { return }
        if Date() < atentoHasta {
            escena.oido()
        } else if !despertado, trasElNombre(t) != nil {
            despertado = true
            motor.timbre()
            escena.estado("listen")
        }
    }

    private func fraseCompleta(_ t: String) {
        let abierta = Date() < atentoHasta
        let orden = trasElNombre(t) ?? (abierta ? t : nil)
        despertado = false
        guard !ocupado, let orden else {
            motor.escuchar()
            return
        }
        Task {
            if orden.isEmpty {
                await decir("Dígame.")
                atento()
            } else {
                atender(orden)
            }
        }
    }

    // MARK: Preguntar desde la app

    func atender(_ t: String) {
        guard !ocupado else { return }
        ocupado = true
        atentoHasta = .distantPast
        escena.texto("", "")
        var c = URLComponents()
        c.scheme = "shortcuts"
        c.host = "x-callback-url"
        c.path = "/run-shortcut"
        c.queryItems = [
            URLQueryItem(name: "name", value: Self.atajo),
            URLQueryItem(name: "input", value: "text"),
            URLQueryItem(name: "text", value: preparar(t)),
            URLQueryItem(name: "x-success", value: "orion://listo"),
            URLQueryItem(name: "x-cancel", value: "orion://fallo"),
            URLQueryItem(name: "x-error", value: "orion://fallo")
        ]
        // En una URL, «+» se leería como espacio.
        c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let u = c.url else { ocupado = false; return }
        UIApplication.shared.open(u) { [weak self] bien in
            guard !bien, let self else { return }
            Task { @MainActor in
                self.ocupado = false
                self.escena.aviso("No he podido abrir Atajos.")
            }
        }
    }

    private func decir(_ t: String) async {
        motor.cortarPasada()
        motor.hablando = true
        enEscena { $0.estado("speak") }
        await voz.hablar(t, ajustes: almacen.ajustes, sesionPropia: !escuchando)
        motor.hablando = false
        enEscena { $0.estado("idle") }
        motor.escuchar()
    }

    func probarVoz() async {
        await decir("Buenas noches. Todos los sistemas están en orden, que ya es más de lo que puede decirse del tiempo.")
        if !voz.usaPropia { escena.aviso("La voz propia no ha cargado. Estoy usando la del sistema.") }
    }
}
