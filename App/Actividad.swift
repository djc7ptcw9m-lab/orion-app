import ActivityKit
import Foundation

/// Isla dinámica y pantalla de bloqueo. Hay una sola actividad, que se crea con la app a la vista.
@MainActor
final class Actividad {
    static let compartida = Actividad()
    private var viva: Activity<OrionAtributos>?

    private init() {
        // Las que quedaran de una sesión anterior se retoman para poder cerrarlas.
        viva = Activity<OrionAtributos>.activities.first
    }

    var disponible: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    func pon(estado: String, titulo: String, inicio: Date?, fin: Date?) async -> Bool {
        guard disponible else { return false }
        let c = ActivityContent(
            state: OrionAtributos.ContentState(estado: String(estado.prefix(40)), titulo: String(titulo.prefix(80)), inicio: inicio, fin: fin),
            staleDate: fin
        )
        if let v = viva, v.activityState == .active || v.activityState == .stale {
            await v.update(c)
            return true
        }
        viva = try? Activity.request(attributes: OrionAtributos(), content: c, pushType: nil)
        return viva != nil
    }

    func quita() async {
        for a in Activity<OrionAtributos>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        viva = nil
    }
}
