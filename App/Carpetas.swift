import QuickLook
import UIKit

/// Carpetas de Archivos o iCloud Drive que la persona ha elegido: ORION busca, lee y abre documentos en ellas. Nunca los cambia ni los borra.
@MainActor
final class Carpetas: NSObject {
    private let ajustes = UserDefaults.standard
    private var vistos: [String: (URL, URL)] = [:]
    private var ficha: (URL, URL)?
    private static let tipos: Set<String> = ["pdf", "docx", "txt", "md", "csv", "html", "eml", "doc", "xlsx", "pptx", "pages", "numbers", "key", "rtf", "png", "jpg", "jpeg", "heic"]

    private var marcas: [Data] {
        get { ajustes.array(forKey: "carpetasDocumentos") as? [Data] ?? [] }
        set { ajustes.set(newValue, forKey: "carpetasDocumentos") }
    }

    private var elegidas: [URL] {
        marcas.compactMap { b in
            var vieja = false
            return try? URL(resolvingBookmarkData: b, bookmarkDataIsStale: &vieja)
        }
    }

    func atiende(_ m: [String: Any], _ orion: Orion) async throws -> Any {
        switch m["que"] as? String {
        case "lista":
            return elegidas.map(\.lastPathComponent)
        case "pon":
            guard let u = await orion.pagina.eligeCarpeta() else { return false }
            let dentro = u.startAccessingSecurityScopedResource()
            defer { if dentro { u.stopAccessingSecurityScopedResource() } }
            guard let b = try? u.bookmarkData() else { throw Fallo("archivo|No he podido recordar esa carpeta.") }
            if !elegidas.contains(where: { $0.path == u.path }) { marcas.append(b) }
            return true
        case "quita":
            marcas = []
            vistos = [:]
            return true
        case "busca":
            return try await busca(m["palabras"] as? [String] ?? [])
        case "lee":
            guard let (u, raiz) = vistos[m["id"] as? String ?? ""] else { throw Fallo("archivo|Ese archivo ya no está. Búscalo otra vez.") }
            return try await Task.detached { try Self.lee(u, raiz) }.value.base64EncodedString()
        case "abre":
            guard let x = vistos[m["id"] as? String ?? ""] else { return false }
            return abre(x, orion.pagina.arriba)
        default:
            throw Fallo("archivo|Petición desconocida.")
        }
    }

    private struct Hallado: Sendable {
        let url: URL
        let raiz: URL
        let puntos: Int
        let fecha: Date
    }

    nonisolated private static func llano(_ t: String) -> String {
        t.precomposedStringWithCanonicalMapping.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_ES")).lowercased()
    }

    private func busca(_ palabras: [String]) async throws -> [[String: Any]] {
        let raices = elegidas
        guard !raices.isEmpty else { throw Fallo("sin_carpetas|Aún no me has dado ninguna carpeta.") }
        let p = palabras.map(Self.llano).filter { !$0.isEmpty }
        let tipos = Self.tipos
        let l = await Task.detached { () -> [Hallado] in
            var r: [Hallado] = []
            var n = 0
            for raiz in raices {
                let dentro = raiz.startAccessingSecurityScopedResource()
                defer { if dentro { raiz.stopAccessingSecurityScopedResource() } }
                let claves: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey]
                guard let e = FileManager.default.enumerator(at: raiz, includingPropertiesForKeys: claves, options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
                while let u = e.nextObject() as? URL {
                    n += 1
                    if n > 40000 { return r }
                    guard tipos.contains(u.pathExtension.lowercased()) else { continue }
                    let nombre = llano(u.deletingPathExtension().lastPathComponent)
                    let ruta = llano(u.deletingLastPathComponent().lastPathComponent)
                    let k = p.reduce(0) { $0 + (nombre.contains($1) ? 3 : ruta.contains($1) ? 1 : 0) }
                    guard k > 0 || p.isEmpty else { continue }
                    let v = try? u.resourceValues(forKeys: Set(claves))
                    r.append(Hallado(url: u, raiz: raiz, puntos: k, fecha: v?.contentModificationDate ?? .distantPast))
                }
            }
            return r
        }.value
        let orden = l.sorted { $0.puntos != $1.puntos ? $0.puntos > $1.puntos : $0.fecha > $1.fecha }.prefix(6)
        vistos = [:]
        return orden.enumerated().map { i, h in
            let id = "\(i)"
            vistos[id] = (h.url, h.raiz)
            return ["id": id, "nombre": h.url.lastPathComponent, "carpeta": h.url.deletingLastPathComponent().lastPathComponent, "puntos": h.puntos, "maximo": p.count * 3, "fecha": h.fecha.timeIntervalSince1970 * 1000]
        }
    }

    /// Si el archivo solo está en iCloud, la lectura coordinada lo descarga antes.
    nonisolated private static func lee(_ u: URL, _ raiz: URL) throws -> Data {
        let dentro = raiz.startAccessingSecurityScopedResource()
        defer { if dentro { raiz.stopAccessingSecurityScopedResource() } }
        var d: Data?
        var e: NSError?
        NSFileCoordinator().coordinate(readingItemAt: u, options: .withoutChanges, error: &e) { d = try? Data(contentsOf: $0) }
        guard let d else { throw Fallo("archivo|No he podido leer ese archivo. Si está solo en iCloud, hace falta conexión.") }
        guard d.count < 25_000_000 else { throw Fallo("archivo|El archivo supera 25 MB.") }
        return d
    }

    private func abre(_ x: (URL, URL), _ v: UIViewController?) -> Bool {
        guard let v, ficha == nil else { return false }
        _ = x.1.startAccessingSecurityScopedResource()
        ficha = x
        let q = QLPreviewController()
        q.dataSource = self
        q.delegate = self
        v.present(q, animated: true)
        return true
    }
}

extension Carpetas: QLPreviewControllerDataSource, QLPreviewControllerDelegate {
    func numberOfPreviewItems(in c: QLPreviewController) -> Int { ficha == nil ? 0 : 1 }
    func previewController(_ c: QLPreviewController, previewItemAt i: Int) -> QLPreviewItem { (ficha?.0 ?? URL(fileURLWithPath: "/")) as NSURL }
    func previewController(_ c: QLPreviewController, editingModeFor item: QLPreviewItem) -> QLPreviewItemEditingMode { .disabled }
    func previewControllerDidDismiss(_ c: QLPreviewController) {
        ficha?.1.stopAccessingSecurityScopedResource()
        ficha = nil
    }
}
