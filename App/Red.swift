import Foundation

/// Lee fuentes públicas de internet: titulares de medios, tiempo y Wikipedia. Solo estas direcciones, sin cookies ni identificación.
enum Red {
    private static let sitios: Set<String> = [
        "feeds.elpais.com", "www.europapress.es", "feeds.bbci.co.uk", "www.eldiario.es", "www.20minutos.es",
        "geocoding-api.open-meteo.com", "api.open-meteo.com", "es.wikipedia.org"
    ]

    private static let sesion: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 8
        c.timeoutIntervalForResource = 12
        c.httpShouldSetCookies = false
        c.httpCookieAcceptPolicy = .never
        c.httpAdditionalHeaders = ["User-Agent": "ORION/1.0 (asistente personal; github.com/djc7ptcw9m-lab/orion-app)", "Accept-Language": "es-ES"]
        return URLSession(configuration: c)
    }()

    /// Devuelve los bytes en base64: cada medio usa su propia codificación y la página sabe leerla.
    static func lee(_ direccion: String) async throws -> String {
        guard let u = URL(string: direccion), u.scheme == "https", let h = u.host(), sitios.contains(h) else { throw Fallo("red|Esa dirección no está permitida.") }
        let d: Data
        let r: URLResponse
        do {
            (d, r) = try await sesion.data(from: u)
        } catch {
            throw Fallo("sin_internet|No hay conexión o la fuente no responde.")
        }
        guard let w = r as? HTTPURLResponse, w.statusCode == 200, w.url?.scheme == "https", d.count < 4_000_000 else { throw Fallo("red|La fuente no ha respondido bien.") }
        return d.base64EncodedString()
    }
}
