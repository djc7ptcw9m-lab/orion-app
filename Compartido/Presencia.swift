import ActivityKit
import AppIntents
import Foundation

/// Lo que enseñan la isla dinámica y la pantalla de bloqueo. Solo estado y cuenta atrás: nunca el contenido de una consulta.
struct OrionAtributos: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var estado: String
        var titulo: String
        var inicio: Date?
        var fin: Date?
    }
}

/// Pasa la petición a la app. En la extensión no hace nada, porque el sistema ejecuta estas acciones en la app.
enum Encargo {
    static let admitidos: Set<String> = ["escucha", "red", "informe", "terminal", "para"]

    @MainActor
    static func pide(_ q: String) {
        #if ORION_APP
        Orion.compartido.pideOrden(q)
        #endif
    }
}

struct EscucharIntent: AppIntent {
    static let title: LocalizedStringResource = "Hablar con ORION"
    static let description = IntentDescription("Abre ORION a la escucha.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Encargo.pide("escucha")
        return .result()
    }
}

struct RedIntent: AppIntent {
    static let title: LocalizedStringResource = "Abrir la red neuronal"
    static let description = IntentDescription("Abre ORION en la red neuronal.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Encargo.pide("red")
        return .result()
    }
}

struct InformeIntent: AppIntent {
    static let title: LocalizedStringResource = "Informe del día de ORION"
    static let description = IntentDescription("Abre ORION y da el informe del día.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Encargo.pide("informe")
        return .result()
    }
}

/// Botón de la actividad en directo: detiene lo que esté en curso sin abrir la app.
struct PararIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Detener ORION"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        Encargo.pide("para")
        return .result()
    }
}
