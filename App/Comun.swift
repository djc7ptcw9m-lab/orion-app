import Foundation
import JavaScriptCore
import UIKit

/// Atiende a la página en lo que toca a la memoria común.
@MainActor
final class Comun {
    private let ajustes = UserDefaults.standard
    private let enlace = Enlace()
    private weak var orion: Orion?
    private var nube: Nube?
    private var candidato: String?

    init(orion: Orion) {
        self.orion = orion
        nube = Llavero.lee().flatMap { Nube(codigo: $0) }
        enlace.aviso = { [weak self] f, x in self?.paso(f, x) }
    }

    /// Clave de la vinculación por la red local. Sin memoria común no la hay.
    var claveSala: Data? { nube?.sala }

    private var equipo: String { Datos.compartido.equipo }

    private var nombre: String { UIDevice.current.userInterfaceIdiom == .pad ? "el iPad" : "el iPhone" }
    private var propio: String { equipo + ".orion" }

    private var carpeta: URL? {
        guard let b = ajustes.data(forKey: "carpeta") else { return nil }
        var vieja = false
        guard let u = try? URL(resolvingBookmarkData: b, bookmarkDataIsStale: &vieja) else { return nil }
        if vieja { recuerda(u) }
        return u
    }

    @discardableResult
    private func recuerda(_ u: URL) -> Bool {
        let dentro = u.startAccessingSecurityScopedResource()
        defer { if dentro { u.stopAccessingSecurityScopedResource() } }
        guard let b = try? u.bookmarkData() else { return false }
        ajustes.set(b, forKey: "carpeta")
        return true
    }

    func atiende(_ m: [String: Any]) async throws -> Any {
        guard let orion else { return false }
        let s = { (k: String) in m[k] as? String ?? "" }
        switch s("que") {
        case "estado":
            let e: [String: Any] = ["id": nube?.id ?? "", "equipo": equipo, "nombre": nombre, "carpeta": carpeta != nil, "trabajo": ajustes.bool(forKey: "trabajo")]
            return String(decoding: try JSONSerialization.data(withJSONObject: e), as: UTF8.self)
        case "crea":
            guard await orion.identificar("Crear la memoria común") else { throw Fallo("nube|Hace falta confirmar que eres tú.") }
            let c = Nube.codigoNuevo()
            try adopta(c)
            return c
        case "une":
            guard let n = Nube(codigo: s("codigo")) else { throw Fallo("nube|El código no es correcto. Revisa las letras.") }
            guard let u = await orion.pagina.eligeCarpeta() else { throw Fallo("nube|Falta elegir la carpeta.") }
            guard n.hayMemoria(u) else { throw Fallo("nube|En esa carpeta no está la memoria de ese código. Si acabas de crearla, espera a que iCloud la suba y repite.") }
            try adopta(s("codigo"))
            recuerda(u)
            return true
        case "carpeta":
            guard let u = await orion.pagina.eligeCarpeta() else { return false }
            guard recuerda(u) else { throw Fallo("nube|No he podido recordar esa carpeta. Elige una de iCloud Drive.") }
            return true
        case "lee":
            guard let n = nube, let u = carpeta else { return "[]" }
            let visto = m["visto"] as? [String: String] ?? [:]
            let p = propio
            let l = try await Task.detached { try n.lee(u, propio: p, visto: visto) }.value
            let j = l.map { ["nombre": $0.nombre, "sello": $0.sello, "texto": $0.texto] }
            return String(decoding: try JSONSerialization.data(withJSONObject: j), as: UTF8.self)
        case "escribe":
            guard let n = nube, let u = carpeta else { return false }
            let t = s("texto")
            let p = propio
            // Si la persona sale de la app, iOS concede unos segundos para terminar.
            let permiso = UIApplication.shared.beginBackgroundTask()
            defer { UIApplication.shared.endBackgroundTask(permiso) }
            try await Task.detached { try n.escribe(u, propio: p, texto: t) }.value
            return true
        case "codigo":
            guard await orion.identificar("Ver el código de recuperación"), let c = Llavero.lee() else { throw Fallo("nube|Hace falta confirmar que eres tú.") }
            return c
        case "copia":
            UIPasteboard.general.setItems([["public.utf8-plain-text": s("texto")]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
            return true
        case "trabajo":
            ajustes.set((m["v"] as? NSNumber)?.boolValue ?? false, forKey: "trabajo")
            return true
        case "ofrece":
            guard await orion.identificar("Vincular otro equipo"), let c = Llavero.lee() else { throw Fallo("nube|Hace falta confirmar que eres tú.") }
            try enlace.ofrece(try JSONSerialization.data(withJSONObject: ["codigo": c, "texto": s("texto")]))
            return true
        case "confirma":
            enlace.confirma()
            return true
        case "busca":
            enlace.busca()
            return true
        case "comprueba":
            try enlace.comprueba(s("codigo"))
            return true
        case "cancela":
            enlace.cancela()
            return true
        case "olvida":
            Llavero.guarda(nil)
            nube = nil
            ajustes.removeObject(forKey: "carpeta")
            ajustes.removeObject(forKey: "vistoFondo")
            return true
        default:
            throw Fallo("nube|Petición desconocida.")
        }
    }

    /// Recibe lo de los demás equipos con la página cerrada. Usa el mismo motor que la página.
    func recibe() async -> Bool {
        guard let n = nube, let u = carpeta else { return false }
        let visto = ajustes.dictionary(forKey: "vistoFondo") as? [String: String] ?? [:]
        let p = propio
        guard let l = try? await Task.detached(operation: { try n.lee(u, propio: p, visto: visto) }).value else { return false }
        if l.isEmpty { return true }
        let datos = Datos.compartido
        guard let f = Bundle.main.url(forResource: "motor", withExtension: "js", subdirectory: "Web"), let codigo = try? String(contentsOf: f, encoding: .utf8), let js = JSContext() else { return false }
        js.evaluateScript(codigo)
        guard let r = js.objectForKeyedSubscript("ORION_MOTOR")?.invokeMethod("fondo", withArguments: [datos.todo(), datos.marcas, l.map(\.texto)]), js.exception == nil,
              let t = r.toString(), let j = try? JSONSerialization.jsonObject(with: Data(t.utf8)) as? [String: Any],
              let cambios = j["cambios"] as? [[String: Any]], let m = j["marcas"],
              let mt = try? JSONSerialization.data(withJSONObject: ["m": m]) else { return false }
        datos.pon(cambios + [["k": Datos.base + "/marcas", "v": String(decoding: mt, as: UTF8.self)]])
        var nuevo = visto
        for h in l { nuevo[h.nombre] = h.sello }
        ajustes.set(nuevo, forKey: "vistoFondo")
        if !cambios.isEmpty { orion?.emite("datos", "") }
        return true
    }

    private func adopta(_ c: String) throws {
        guard let n = Nube(codigo: c), Llavero.guarda(c) else { throw Fallo("nube|No se ha podido guardar el código en el llavero.") }
        nube = n
    }

    private func paso(_ f: String, _ x: String) {
        var dato = x
        if f == "recibido" {
            guard let j = try? JSONSerialization.jsonObject(with: Data(x.utf8)) as? [String: String], let c = j["codigo"], let t = j["texto"], (try? adopta(c)) != nil else {
                orion?.emite("vinculo", ["error", "La memoria ha llegado dañada. Vuelve a intentarlo."])
                return
            }
            dato = t
        }
        orion?.emite("vinculo", [f, dato])
    }
}
