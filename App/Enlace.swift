import CryptoKit
import Foundation
import Network

/// Vincula dos equipos en la misma wifi. Cada uno crea una clave de un solo uso; el código de seis cifras sale de las dos,
/// así que solo coincide si nadie se ha puesto en medio. El que se une se compromete antes de ver la clave del otro.
final class Enlace {
    /// Fases: codigo, coincide, hecho, listo, recibido y error.
    var aviso: ((String, String) -> Void)?

    private static let tipo = "_orion._tcp"
    private var oyente: NWListener?
    private var rastreo: NWBrowser?
    private var conexion: NWConnection?
    private var tarea: Task<Void, Never>?
    private var permiso: CheckedContinuation<Void, Error>?
    private var esperado = ""
    private var intentos = 0

    private static var red: NWParameters {
        let p = NWParameters.tcp
        p.includePeerToPeer = true
        return p
    }

    // MARK: El que ya tiene la memoria

    func ofrece(_ paquete: Data) throws {
        cancela()
        let o = try NWListener(using: Self.red)
        o.service = NWListener.Service(name: "ORION-" + String(UUID().uuidString.prefix(6)), type: Self.tipo)
        o.newConnectionHandler = { [weak self] c in
            guard let self, self.conexion == nil else { c.cancel(); return }
            self.conexion = c
            c.start(queue: .main)
            self.tarea = Task { await self.vigila { try await self.entrega(c, paquete) } }
        }
        o.stateUpdateHandler = { [weak self] e in
            if case .failed = e { self?.aviso?("error", "No se ha podido usar la wifi. Revisa el permiso de Red local en Ajustes.") }
        }
        oyente = o
        o.start(queue: .main)
    }

    private func entrega(_ c: NWConnection, _ paquete: Data) async throws {
        let compromiso = try await recibe(c, tope: 32)
        let mia = Curve25519.KeyAgreement.PrivateKey()
        let a = mia.publicKey.rawRepresentation + azar()
        try await manda(c, a)
        let b = try await recibe(c, tope: 64)
        guard b.count == 64, Data(SHA256.hash(data: b)) == compromiso else { throw Fallo("enlace|La conexión no es fiable. Vuelve a empezar.") }
        let (k, cifras) = try acuerda(mia, suya: b.prefix(32), a: a, b: b)
        await avisa("codigo", cifras)
        let r = try await recibe(c, tope: 200)
        guard try AES.GCM.open(AES.GCM.SealedBox(combined: r), using: k) == Data("coincide".utf8) else { throw Fallo("enlace|El código no coincide.") }
        await avisa("coincide", "")
        try await withCheckedThrowingContinuation { (p: CheckedContinuation<Void, Error>) in
            DispatchQueue.main.async { self.permiso = p }
        }
        try await manda(c, AES.GCM.seal(paquete, using: k).combined ?? Data())
        _ = try await recibe(c, tope: 200)
        await avisa("hecho", "")
    }

    /// La persona ha comprobado que el otro equipo da el código por bueno.
    func confirma() {
        let p = permiso
        permiso = nil
        p?.resume()
    }

    // MARK: El que se une

    func busca() {
        cancela()
        let b = NWBrowser(for: .bonjour(type: Self.tipo, domain: nil), using: Self.red)
        b.browseResultsChangedHandler = { [weak self] r, _ in
            guard let self, self.conexion == nil, let x = r.first else { return }
            let c = NWConnection(to: x.endpoint, using: Self.red)
            self.conexion = c
            c.start(queue: .main)
            self.tarea = Task { await self.vigila { try await self.pide(c) } }
        }
        b.stateUpdateHandler = { [weak self] e in
            if case .failed = e { self?.aviso?("error", "No se ha podido usar la wifi. Revisa el permiso de Red local en Ajustes.") }
        }
        rastreo = b
        b.start(queue: .main)
    }

    private func pide(_ c: NWConnection) async throws {
        let mia = Curve25519.KeyAgreement.PrivateKey()
        let b = mia.publicKey.rawRepresentation + azar()
        try await manda(c, Data(SHA256.hash(data: b)))
        let a = try await recibe(c, tope: 64)
        guard a.count == 64 else { throw Fallo("enlace|El otro equipo no ha respondido bien.") }
        try await manda(c, b)
        let (k, cifras) = try acuerda(mia, suya: a.prefix(32), a: a, b: b)
        await MainActor.run {
            self.esperado = cifras
            self.intentos = 0
        }
        await avisa("listo", "")
        try await withCheckedThrowingContinuation { (p: CheckedContinuation<Void, Error>) in
            DispatchQueue.main.async { self.permiso = p }
        }
        try await manda(c, AES.GCM.seal(Data("coincide".utf8), using: k).combined ?? Data())
        let r = try await recibe(c, tope: 64_000_000)
        let p = try AES.GCM.open(AES.GCM.SealedBox(combined: r), using: k)
        try await manda(c, Data("recibido".utf8))
        await avisa("recibido", String(decoding: p, as: UTF8.self))
    }

    func comprueba(_ t: String) throws {
        guard !esperado.isEmpty else { throw Fallo("enlace|Aún no he encontrado el otro equipo.") }
        guard t.filter(\.isNumber) == esperado else {
            intentos += 1
            if intentos >= 3 {
                cancela()
                throw Fallo("enlace|Tres códigos incorrectos. Vuelve a empezar en los dos equipos.")
            }
            throw Fallo("enlace|Ese código no coincide. Míralo otra vez en el otro equipo.")
        }
        confirma()
    }

    // MARK: Común

    func cancela() {
        oyente?.cancel()
        rastreo?.cancel()
        conexion?.cancel()
        tarea?.cancel()
        oyente = nil
        rastreo = nil
        conexion = nil
        tarea = nil
        esperado = ""
        let p = permiso
        permiso = nil
        p?.resume(throwing: CancellationError())
    }

    private func vigila(_ f: () async throws -> Void) async {
        do { try await f() } catch {
            if Task.isCancelled || error is CancellationError { return }
            await avisa("error", (error as? Fallo)?.texto.components(separatedBy: "|").last ?? "Se ha cortado la conexión. Vuelve a empezar en los dos equipos.")
        }
    }

    @MainActor
    private func avisa(_ f: String, _ x: String) { aviso?(f, x) }

    private func azar() -> Data { SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) } }

    private func acuerda(_ mia: Curve25519.KeyAgreement.PrivateKey, suya: Data, a: Data, b: Data) throws -> (SymmetricKey, String) {
        let s = try mia.sharedSecretFromKeyAgreement(with: Curve25519.KeyAgreement.PublicKey(rawRepresentation: Data(suya)))
        let k = s.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(SHA256.hash(data: a + b)), sharedInfo: Data("orion-enlace-1".utf8), outputByteCount: 32)
        var n: UInt64 = 0
        for x in SHA256.hash(data: Data("cifras".utf8) + a + b).prefix(8) { n = n << 8 | UInt64(x) }
        return (k, String(format: "%06llu", n % 1_000_000))
    }

    private func manda(_ c: NWConnection, _ d: Data) async throws {
        var n = UInt32(d.count).bigEndian
        let t = Data(bytes: &n, count: 4) + d
        try await withCheckedThrowingContinuation { (k: CheckedContinuation<Void, Error>) in
            c.send(content: t, completion: .contentProcessed { e in
                if let e { k.resume(throwing: e) } else { k.resume() }
            })
        }
    }

    private func recibe(_ c: NWConnection, tope: Int) async throws -> Data {
        var n = 0
        for x in try await justos(c, 4) { n = n << 8 | Int(x) }
        guard n > 0, n <= tope else { throw Fallo("enlace|Respuesta no válida del otro equipo.") }
        return try await justos(c, n)
    }

    private func justos(_ c: NWConnection, _ n: Int) async throws -> Data {
        try await withCheckedThrowingContinuation { (k: CheckedContinuation<Data, Error>) in
            c.receive(minimumIncompleteLength: n, maximumLength: n) { d, _, _, e in
                if let d, d.count == n { k.resume(returning: d) } else { k.resume(throwing: e ?? .posix(.ECONNRESET)) }
            }
        }
    }
}
