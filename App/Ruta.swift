import CoreLocation
import MapKit

/// Calcula rutas con Mapas de Apple. La ubicación solo se consulta si no se ha dicho desde dónde se sale.
@MainActor
final class Ruta: NSObject, CLLocationManagerDelegate {
    static let compartida = Ruta()
    private let gestor = CLLocationManager()
    private var alPermiso: CheckedContinuation<Bool, Never>?

    private struct Resultado: Encodable {
        let origen: String
        let destino: String
        let minutos: Int
        let km: Double
        let puntos: [[Double]]
    }

    func calcula(destino: String, origen: String, modo: String) async throws -> String {
        let r = MKDirections.Request()
        if origen.isEmpty {
            guard await permiso() else { throw Fallo("dispositivo|Ubicación no autorizada. Indique el punto de salida.") }
            r.source = MKMapItem.forCurrentLocation()
        } else {
            r.source = try await lugar(origen)
        }
        let fin = try await lugar(destino)
        r.destination = fin
        r.transportType = modo == "walking" ? .walking : modo == "transit" ? .transit : .automobile
        let de = origen.isEmpty ? "ubicación actual" : r.source?.name ?? origen
        let a = fin.name ?? destino
        let x: Resultado
        do {
            if modo == "transit" {
                // Mapas no entrega el recorrido en transporte público, solo la duración.
                let t = try await MKDirections(request: r).calculateETA()
                x = Resultado(origen: de, destino: a, minutos: Int(t.expectedTravelTime / 60), km: t.distance / 1000, puntos: [])
            } else {
                guard let v = try await MKDirections(request: r).calculate().routes.first else { throw Fallo("dispositivo|No se ha encontrado una ruta.") }
                x = Resultado(origen: de, destino: a, minutos: Int(v.expectedTravelTime / 60), km: v.distance / 1000, puntos: Self.puntos(v.polyline))
            }
        } catch let e as Fallo {
            throw e
        } catch {
            throw Fallo("sin_internet|Mapas no ha devuelto la ruta. Requiere conexión.")
        }
        return String(decoding: try JSONEncoder().encode(x), as: UTF8.self)
    }

    private func lugar(_ t: String) async throws -> MKMapItem {
        let p = MKLocalSearch.Request()
        p.naturalLanguageQuery = t
        guard let x = try? await MKLocalSearch(request: p).start().mapItems.first else { throw Fallo("dispositivo|No se ha localizado «\(t)».") }
        return x
    }

    /// Hasta cien puntos repartidos por el recorrido, suficientes para dibujarlo.
    private static func puntos(_ l: MKPolyline) -> [[Double]] {
        guard l.pointCount > 1 else { return [] }
        var c = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: l.pointCount)
        l.getCoordinates(&c, range: NSRange(location: 0, length: l.pointCount))
        let n = min(100, c.count)
        return (0..<n).map { i in
            let p = c[i * (c.count - 1) / (n - 1)]
            return [(p.latitude * 1e5).rounded() / 1e5, (p.longitude * 1e5).rounded() / 1e5]
        }
    }

    private func permiso() async -> Bool {
        switch gestor.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: return true
        case .notDetermined:
            guard alPermiso == nil else { return false }
            return await withCheckedContinuation { k in
                alPermiso = k
                gestor.delegate = self
                gestor.requestWhenInUseAuthorization()
            }
        default: return false
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ g: CLLocationManager) {
        let e = g.authorizationStatus
        guard e != .notDetermined else { return }
        Task { @MainActor in
            let k = alPermiso
            alPermiso = nil
            k?.resume(returning: e == .authorizedWhenInUse || e == .authorizedAlways)
        }
    }
}
