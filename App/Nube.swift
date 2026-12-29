import CryptoKit
import Foundation
import Security

/// La memoria común en una carpeta de iCloud Drive. Cada equipo escribe solo su archivo, cifrado, y lee los demás.
/// Formato: «ORN1» + AES-GCM (nonce, texto, sello) de un JSON comprimido con DEFLATE.
struct Nube {
    static let letras = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
    private static let marca = Data("ORN1".utf8)

    let clave: SymmetricKey
    /// Para el paso de contenido entre dispositivos por la red local.
    let sala: Data
    let id: String

    /// El código lleva 120 bits al azar y una letra de control.
    static func codigoNuevo() -> String {
        var c = (0..<24).map { _ in letras.randomElement()! }
        c.append(control(c))
        return stride(from: 0, to: 25, by: 5).map { String(c[$0..<$0 + 5]) }.joined(separator: "-")
    }

    private static func control(_ c: [Character]) -> Character {
        var n = 0
        for (i, l) in c.enumerated() { n += (letras.firstIndex(of: l) ?? 0) * (i + 1) }
        return letras[n % 31]
    }

    init?(codigo: String) {
        let c = codigo.uppercased().compactMap { l -> Character? in
            let x: Character = l == "O" ? "0" : (l == "I" || l == "L") ? "1" : l
            return Self.letras.contains(x) ? x : nil
        }
        guard c.count == 25, Self.control(Array(c.prefix(24))) == c[24] else { return nil }
        let base = SymmetricKey(data: Data(String(c.prefix(24)).utf8))
        let sal = Data("orion-memoria-1".utf8)
        clave = HKDF<SHA256>.deriveKey(inputKeyMaterial: base, salt: sal, info: Data("datos".utf8), outputByteCount: 32)
        sala = HKDF<SHA256>.deriveKey(inputKeyMaterial: base, salt: sal, info: Data("sala".utf8), outputByteCount: 32).withUnsafeBytes { Data($0) }
        let i = HKDF<SHA256>.deriveKey(inputKeyMaterial: base, salt: sal, info: Data("id".utf8), outputByteCount: 6)
        id = i.withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() }
    }

    func sella(_ texto: String, nombre: String) throws -> Data {
        let d = try (Data(texto.utf8) as NSData).compressed(using: .zlib) as Data
        guard let s = try AES.GCM.seal(d, using: clave, authenticating: Data("\(id)/\(nombre)".utf8)).combined else { throw Fallo("nube|No se ha podido cifrar.") }
        return Self.marca + s
    }

    func abre(_ d: Data, nombre: String) throws -> String {
        guard d.prefix(4) == Self.marca else { throw Fallo("nube|El archivo no es de ORION.") }
        let caja = try AES.GCM.SealedBox(combined: Data(d.dropFirst(4)))
        let c = try AES.GCM.open(caja, using: clave, authenticating: Data("\(id)/\(nombre)".utf8))
        return String(decoding: try (c as NSData).decompressed(using: .zlib) as Data, as: UTF8.self)
    }

    // MARK: Carpeta

    /// «ORION-xxxx» dentro de la carpeta elegida, o la propia carpeta si ya es esa.
    func directorio(_ elegida: URL) -> URL {
        elegida.lastPathComponent == "ORION-" + id ? elegida : elegida.appending(path: "ORION-" + id, directoryHint: .isDirectory)
    }

    struct Hoja {
        let nombre: String
        let sello: String
        let texto: String
    }

    /// Lee los archivos de los demás equipos que hayan cambiado. Los que iCloud aún no ha bajado se piden y quedan para la próxima vuelta.
    func lee(_ elegida: URL, propio: String, visto: [String: String]) throws -> [Hoja] {
        let dentro = elegida.startAccessingSecurityScopedResource()
        defer { if dentro { elegida.stopAccessingSecurityScopedResource() } }
        let f = FileManager.default
        let dir = directorio(elegida)
        guard f.fileExists(atPath: dir.path) else { return [] }
        let datos: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey, .ubiquitousItemDownloadingStatusKey]
        var hojas: [Hoja] = []
        for u in try f.contentsOfDirectory(at: dir, includingPropertiesForKeys: Array(datos)) {
            let n = u.lastPathComponent
            if n.hasPrefix("."), n.hasSuffix(".icloud") {
                try? f.startDownloadingUbiquitousItem(at: dir.appending(path: String(n.dropFirst().dropLast(7))))
                continue
            }
            guard n.hasSuffix(".orion"), n != propio else { continue }
            let v = try u.resourceValues(forKeys: datos)
            if let e = v.ubiquitousItemDownloadingStatus, e != .current {
                try? f.startDownloadingUbiquitousItem(at: u)
                if e == .notDownloaded { continue }
            }
            let sello = "\(v.contentModificationDate?.timeIntervalSince1970 ?? 0)-\(v.fileSize ?? 0)"
            if visto[n] == sello { continue }
            var d: Data?
            var e: NSError?
            NSFileCoordinator().coordinate(readingItemAt: u, options: .withoutChanges, error: &e) { d = try? Data(contentsOf: $0) }
            // Un archivo a medio subir no supera el sello: se vuelve a intentar cuando cambie.
            if let d, let t = try? abre(d, nombre: n) { hojas.append(Hoja(nombre: n, sello: sello, texto: t)) }
        }
        return hojas
    }

    func escribe(_ elegida: URL, propio: String, texto: String) throws {
        let dentro = elegida.startAccessingSecurityScopedResource()
        defer { if dentro { elegida.stopAccessingSecurityScopedResource() } }
        let dir = directorio(elegida)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let d = try sella(texto, nombre: propio)
        var e: NSError?
        var fallo: Error?
        NSFileCoordinator().coordinate(writingItemAt: dir.appending(path: propio), options: .forReplacing, error: &e) {
            do { try d.write(to: $0) } catch { fallo = error }
        }
        if let x = e ?? fallo { throw x }
    }

    func hayMemoria(_ elegida: URL) -> Bool {
        let dentro = elegida.startAccessingSecurityScopedResource()
        defer { if dentro { elegida.stopAccessingSecurityScopedResource() } }
        let l = (try? FileManager.default.contentsOfDirectory(atPath: directorio(elegida).path)) ?? []
        return l.contains { $0.contains(".orion") }
    }
}

/// El código de la memoria, en el llavero y solo en este dispositivo.
enum Llavero {
    private static var base: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "es.orion.memoria", kSecAttrAccount as String: "codigo"]
    }

    static func lee() -> String? {
        var q = base
        q[kSecReturnData as String] = true
        var r: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    @discardableResult
    static func guarda(_ c: String?) -> Bool {
        SecItemDelete(base as CFDictionary)
        guard let c else { return true }
        var q = base
        q[kSecValueData as String] = Data(c.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}
