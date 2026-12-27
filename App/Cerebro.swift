import Foundation
import FoundationModels

/// Modelo de Apple dentro del dispositivo: gratis, sin conexión y sin enviar nada fuera.
@MainActor
enum Cerebro {
    static func responde(instrucciones: String, pregunta: String, documento: Bool = false, alAvanzar: @escaping (String) -> Void) async throws -> String {
        // Para leer documentos propios Apple ofrece un filtro menos estricto; en lo demás, el normal.
        let modelo = documento ? SystemLanguageModel(guardrails: .permissiveContentTransformations) : SystemLanguageModel.default
        switch modelo.availability {
        case .available:
            break
        case .unavailable(let motivo):
            throw Fallo("sin_modelo|" + explica(motivo))
        @unknown default:
            throw Fallo("sin_modelo|El modelo del dispositivo no está disponible.")
        }
        do {
            return try await genera(modelo, instrucciones, pregunta, documento, alAvanzar)
        } catch {
            let e = String(describing: error).lowercased()
            if e.contains("contextwindow") || e.contains("contextsize") {
                // No cabe: se conserva el final, donde está la pregunta.
                return try await genera(modelo, instrucciones, String(pregunta.suffix(3000)), documento, alAvanzar)
            }
            if e.contains("guardrail") || e.contains("refusal") { throw Fallo("rechazado|El modelo ha preferido no responder.") }
            if e.contains("language") { throw Fallo("sin_modelo|El modelo del dispositivo no admite este idioma. Revisa el idioma de Apple Intelligence en Ajustes.") }
            throw Fallo("modelo|" + error.localizedDescription)
        }
    }

    private static func genera(_ m: SystemLanguageModel, _ i: String, _ p: String, _ doc: Bool, _ f: (String) -> Void) async throws -> String {
        let s = LanguageModelSession(model: m, instructions: i)
        var t = ""
        var o = GenerationOptions()
        // Con documentos, menos inventiva.
        if doc { o.temperature = 0.2 }
        for try await parte in s.streamResponse(to: p, options: o) {
            t = parte.content
            f(t)
        }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func explica(_ m: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch m {
        case .appleIntelligenceNotEnabled:
            return "Para responder necesito Apple Intelligence. Actívalo en Ajustes, Apple Intelligence y Siri."
        case .modelNotReady:
            return "El modelo del dispositivo se está descargando. Déjalo con wifi y cargando, y prueba dentro de un rato."
        case .deviceNotEligible:
            return "Este dispositivo no admite el modelo local de Apple."
        @unknown default:
            return "El modelo del dispositivo no está disponible ahora."
        }
    }
}
