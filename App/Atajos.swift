import AppIntents

/// Primer paso del atajo: convierte lo dictado en lo que se envía a Claude.
struct PrepararIntent: AppIntent {
    static let title: LocalizedStringResource = "Preparar pregunta"
    static let description = IntentDescription("Añade el carácter y la memoria de ORION a tu pregunta. El resultado va a «Preguntar a Claude».")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Pregunta")
    var pregunta: String

    static var parameterSummary: some ParameterSummary { Summary("Preparar \(\.$pregunta) para Claude") }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: Orion.compartido.preparar(pregunta))
    }
}

/// Último paso: guarda la respuesta y la dice con la voz de ORION, sin abrir la app.
struct ResponderIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Responder con la voz de ORION"
    static let description = IntentDescription("Guarda la respuesta en la red neuronal y la dice con la voz de ORION.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Respuesta")
    var respuesta: String

    static var parameterSummary: some ParameterSummary { Summary("Decir \(\.$respuesta) con la voz de ORION") }

    @MainActor
    func perform() async throws -> some IntentResult {
        await Orion.compartido.llega(respuesta)
        return .result()
    }
}
