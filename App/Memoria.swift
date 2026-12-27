import Foundation
import SwiftUI

struct Recuerdo: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var texto: String
    var categoria: String
}

/// Una pregunta con su respuesta. Es lo que alimenta el registro y la red neuronal.
struct Turno: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var fecha = Date()
    var pregunta: String
    var respuesta: String
}

struct Regla: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var cuando: String
    var hacer: String
}

/// Todos los ajustes. Al añadir un campo basta con darle un valor por defecto.
struct Ajustes: Codable, Equatable {
    var nombre = "Orión"
    var trato = ""
    var ciudad = ""
    var tuteo = false
    var ironia = "habitual"
    var extension_ = "normal"
    var epico = true
    var temas = ""
    var notas = ""
    var robot = 0.35
    var tono = 0.92
    var velocidad = 1.0
    var pausa = 1.4
    var atencion = 8.0
    var escucharAlAbrir = false
    var pantallaEncendida = true
    var pedirCara = true
    var usarMemoria = true
    var usarTrabajo = false
}

/// Memoria local. Vive solo en este dispositivo, en un archivo protegido por iOS.
@MainActor
final class Almacen: ObservableObject {
    static let categorias = ["Sobre ti", "Personas", "Gustos", "Rutinas", "Fechas importantes", "Proyectos y trabajo", "Viajes y compras", "Salud"]

    @Published var ajustes = Ajustes() { didSet { if ajustes != oldValue { guardar() } } }
    @Published var recuerdos: [Recuerdo] = [] { didSet { guardar() } }
    @Published var reglas: [Regla] = [] { didSet { guardar() } }
    @Published var turnos: [Turno] = [] { didSet { guardar() } }

    private struct Caja: Codable {
        var recuerdos: [Recuerdo]
        var reglas: [Regla]
        var turnos: [Turno]
    }

    private var cargando = true
    private let carpeta: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        carpeta = base.appendingPathComponent("Orion", isDirectory: true)
        try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        cargar()
        cargando = false
    }

    private func cargar() {
        if let d = try? Data(contentsOf: carpeta.appendingPathComponent("memoria.json")),
           let c = try? JSONDecoder().decode(Caja.self, from: d) {
            recuerdos = c.recuerdos
            reglas = c.reglas
            turnos = c.turnos
        }
        if let d = try? Data(contentsOf: carpeta.appendingPathComponent("ajustes.json")),
           let guardado = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
           let porDefecto = try? JSONEncoder().encode(Ajustes()),
           var mezcla = (try? JSONSerialization.jsonObject(with: porDefecto)) as? [String: Any] {
            mezcla.merge(guardado) { _, nuevo in nuevo }
            if let m = try? JSONSerialization.data(withJSONObject: mezcla),
               let a = try? JSONDecoder().decode(Ajustes.self, from: m) {
                ajustes = a
            }
        }
    }

    private func guardar() {
        guard !cargando else { return }
        let opciones: Data.WritingOptions = [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        if let d = try? JSONEncoder().encode(Caja(recuerdos: recuerdos, reglas: reglas, turnos: turnos)) {
            try? d.write(to: carpeta.appendingPathComponent("memoria.json"), options: opciones)
        }
        if let d = try? JSONEncoder().encode(ajustes) {
            try? d.write(to: carpeta.appendingPathComponent("ajustes.json"), options: opciones)
        }
    }

    /// Importa la copia que descarga la versión web (Ajustes, Datos).
    func importar(_ url: URL) throws -> Int {
        let acceso = url.startAccessingSecurityScopedResource()
        defer { if acceso { url.stopAccessingSecurityScopedResource() } }
        let d = try Data(contentsOf: url)
        guard let o = try JSONSerialization.jsonObject(with: d) as? [String: Any], o["orion"] as? Int == 1 else {
            throw Fallo("El archivo no es una copia de ORION.")
        }
        var n = 0
        for m in o["memoria"] as? [[String: Any]] ?? [] {
            guard let t = m["text"] as? String, !recuerdos.contains(where: { $0.texto == t }) else { continue }
            recuerdos.append(Recuerdo(texto: t, categoria: m["cat"] as? String ?? Self.categorias[0]))
            n += 1
        }
        for c in o["cosas"] as? [[String: Any]] ?? [] where c["kind"] as? String == "regla" {
            guard let a = c["title"] as? String, let b = c["text"] as? String,
                  !reglas.contains(where: { $0.cuando == a }) else { continue }
            reglas.append(Regla(cuando: a, hacer: b))
            n += 1
        }
        if let p = o["prefs"] as? [String: Any] {
            if let v = p["trato"] as? String, !v.isEmpty { ajustes.trato = v }
            if let v = p["city"] as? String, !v.isEmpty { ajustes.ciudad = v }
            if let v = p["notes"] as? String, !v.isEmpty { ajustes.notas = v }
            if let v = p["temas"] as? String, !v.isEmpty { ajustes.temas = v }
            if let v = p["persona"] as? String { ajustes.tuteo = v == "tu" }
        }
        return n
    }
}

struct Fallo: LocalizedError {
    let texto: String
    init(_ t: String) { texto = t }
    var errorDescription: String? { texto }
}

