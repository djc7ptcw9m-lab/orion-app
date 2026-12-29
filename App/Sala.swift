import CryptoKit
import Foundation
import Network

/// Paso de contenido entre dispositivos vinculados, en la red local y con ORION abierto en ambos.
/// Cada conexión acuerda una clave de un solo uso mezclada con la de la memoria común, que nunca viaja.
/// Mismo protocolo que `pc/enlace.py`: el ordenador se conecta a la app; entre dos dispositivos de Apple, el de nombre menor al otro.
@MainActor
final class Sala {
    nonisolated static let tope = 8_000_000
    private static let tipo = "_orion-sala._tcp"
    private static let marca = Data("ORNP".utf8)

    private let clave: Data
    private let alRecibir: (String) -> Void
    private let nombre = "ORION-" + String(UUID().uuidString.prefix(8))
    private var oyente: NWListener?
    private var rastreo: NWBrowser?
    private var pares: [ObjectIdentifier: Par] = [:]
    private var salientes: [String: NWConnection] = [:]
    private var reintento: Task<Void, Never>?

    /// Una conexión ya comprobada. La cuenta de cada sentido impide repetir o alterar mensajes.
    private final class Par {
        let c: NWConnection
        let ida: SymmetricKey
        let vuelta: SymmetricKey
        var va: UInt64 = 0
        var viene: UInt64 = 0
        init(_ c: NWConnection, _ ida: SymmetricKey, _ vuelta: SymmetricKey) {
            self.c = c
            self.ida = ida
            self.vuelta = vuelta
        }
    }

    init(clave: Data, alRecibir: @escaping (String) -> Void) {
        self.clave = clave
        self.alRecibir = alRecibir
    }

    func sigue() {
        guard oyente == nil else { return }
        if let o = try? NWListener(using: .tcp) {
            o.service = NWListener.Service(name: nombre, type: Self.tipo)
            o.newConnectionHandler = { [weak self] c in
                MainActor.assumeIsolated {
                    guard let self, self.pares.count < 8 else { c.cancel(); return }
                    self.atiende(c, inicia: false, a: nil)
                }
            }
            o.start(queue: .main)
            oyente = o
        }
        busca()
        reintento = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                self?.conecta()
            }
        }
    }

    func pausa() {
        reintento?.cancel()
        reintento = nil
        oyente?.cancel()
        oyente = nil
        rastreo?.cancel()
        rastreo = nil
        for p in pares.values { p.c.cancel() }
        for c in salientes.values { c.cancel() }
        pares = [:]
        salientes = [:]
    }

    func manda(_ t: String) {
        let d = Data(t.utf8)
        for (k, p) in pares {
            guard let m = Self.cierra(d, p) else { continue }
            p.c.send(content: Self.trama(m), completion: .contentProcessed { [weak self] e in
                guard e != nil else { return }
                MainActor.assumeIsolated { self?.quita(k) }
            })
        }
    }

    // MARK: Conexión

    private func busca() {
        let b = NWBrowser(for: .bonjour(type: Self.tipo, domain: nil), using: .tcp)
        b.browseResultsChangedHandler = { [weak self] _, _ in MainActor.assumeIsolated { self?.conecta() } }
        b.start(queue: .main)
        rastreo = b
    }

    private func conecta() {
        for r in rastreo?.browseResults ?? [] {
            guard case let .service(n, _, _, _) = r.endpoint, nombre < n, salientes[n] == nil else { continue }
            let c = NWConnection(to: r.endpoint, using: .tcp)
            salientes[n] = c
            atiende(c, inicia: true, a: n)
        }
    }

    private func atiende(_ c: NWConnection, inicia: Bool, a destino: String?) {
        c.start(queue: .main)
        let id = ObjectIdentifier(c)
        let plazo = Task {
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { c.cancel() }
        }
        Task { [weak self] in
            do {
                guard let clave = self?.clave else { return }
                let p = try await Self.saluda(c, clave, inicia: inicia)
                plazo.cancel()
                self?.pares[id] = p
                while true {
                    let d = try Self.abre(try await Self.recibe(c, tope: Self.tope + 16), p)
                    self?.alRecibir(String(decoding: d, as: UTF8.self))
                }
            } catch {}
            plazo.cancel()
            c.cancel()
            self?.quita(id)
            if let destino {
                // Un ORION con otra memoria no se reintenta sin parar.
                try? await Task.sleep(for: .seconds(15))
                if self?.salientes[destino] === c { self?.salientes[destino] = nil }
            }
        }
    }

    private func quita(_ k: ObjectIdentifier) {
        pares[k]?.c.cancel()
        pares[k] = nil
    }

    private static func saluda(_ c: NWConnection, _ base: Data, inicia: Bool) async throws -> Par {
        let mia = Curve25519.KeyAgreement.PrivateKey()
        let pub = mia.publicKey.rawRepresentation
        try await envia(c, marca + pub)
        let r = try await recibe(c, tope: 36)
        guard r.count == 36, r.prefix(4) == marca else { throw Fallo("enlace|No es ORION.") }
        let suya = Data(r.dropFirst(4))
        let s = try mia.sharedSecretFromKeyAgreement(with: Curve25519.KeyAgreement.PublicKey(rawRepresentation: suya))
        let junto = s.withUnsafeBytes { Data($0) } + base
        let sal = Data(SHA256.hash(data: inicia ? pub + suya : suya + pub))
        let k = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: junto), salt: sal, info: Data("orion-sala-1".utf8), outputByteCount: 64).withUnsafeBytes { Data($0) }
        let uno = SymmetricKey(data: Data(k.prefix(32)))
        let dos = SymmetricKey(data: Data(k.suffix(32)))
        let p = Par(c, inicia ? uno : dos, inicia ? dos : uno)
        guard let h = cierra(Data("hola".utf8), p) else { throw Fallo("enlace|No se ha podido cifrar.") }
        try await envia(c, h)
        guard try abre(try await recibe(c, tope: 64), p) == Data("hola".utf8) else { throw Fallo("enlace|Clave distinta.") }
        return p
    }

    // MARK: Tramas

    private static func sello(_ n: UInt64) throws -> AES.GCM.Nonce {
        var x = n.bigEndian
        return try AES.GCM.Nonce(data: Data(count: 4) + Data(bytes: &x, count: 8))
    }

    private static func cierra(_ d: Data, _ p: Par) -> Data? {
        guard let n = try? sello(p.va), let b = try? AES.GCM.seal(d, using: p.ida, nonce: n) else { return nil }
        p.va += 1
        return b.ciphertext + b.tag
    }

    private static func abre(_ d: Data, _ p: Par) throws -> Data {
        guard d.count >= 16 else { throw Fallo("enlace|Mensaje no válido.") }
        let b = try AES.GCM.SealedBox(nonce: sello(p.viene), ciphertext: Data(d.dropLast(16)), tag: Data(d.suffix(16)))
        let r = try AES.GCM.open(b, using: p.vuelta)
        p.viene += 1
        return r
    }

    private static func trama(_ d: Data) -> Data {
        var n = UInt32(d.count).bigEndian
        return Data(bytes: &n, count: 4) + d
    }

    private static func envia(_ c: NWConnection, _ d: Data) async throws {
        try await withCheckedThrowingContinuation { (k: CheckedContinuation<Void, Error>) in
            c.send(content: trama(d), completion: .contentProcessed { e in
                if let e { k.resume(throwing: e) } else { k.resume() }
            })
        }
    }

    private static func recibe(_ c: NWConnection, tope: Int) async throws -> Data {
        var n = 0
        for x in try await justos(c, 4) { n = n << 8 | Int(x) }
        guard n > 0, n <= tope else { throw Fallo("enlace|Tamaño no válido.") }
        return try await justos(c, n)
    }

    private static func justos(_ c: NWConnection, _ n: Int) async throws -> Data {
        try await withCheckedThrowingContinuation { (k: CheckedContinuation<Data, Error>) in
            c.receive(minimumIncompleteLength: n, maximumLength: n) { d, _, _, e in
                if let d, d.count == n { k.resume(returning: d) } else { k.resume(throwing: e ?? .posix(.ECONNRESET)) }
            }
        }
    }
}
