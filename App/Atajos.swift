import AppIntents

/// «Oye Siri, pregunta a Orión»: responde en el dispositivo, con la voz de ORION y sin abrir nada.
struct PreguntarIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Preguntar a ORION"
    static let description = IntentDescription("Responde sin internet, con la voz de ORION, y lo guarda en su red neuronal.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Pregunta", requestValueDialog: "Dígame.")
    var pregunta: String

    static var parameterSummary: some ParameterSummary { Summary("Preguntar \(\.$pregunta) a ORION") }

    @MainActor
    private func contesta() async -> String {
        do {
            return try await Orion.compartido.responde(pregunta)
        } catch {
            return error.localizedDescription.components(separatedBy: "|").last ?? "No he podido responder."
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let r = await contesta()
        // La voz sigue sonando aunque la acción ya haya terminado.
        Task { await Orion.compartido.di(r) }
        return .result(value: r)
    }
}

/// Dice con la voz de ORION la respuesta que llegue de otra acción, por ejemplo «Preguntar a Claude».
struct ResponderIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Responder con la voz de ORION"
    static let description = IntentDescription("Guarda la respuesta en la red neuronal y la dice con la voz de ORION.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Pregunta")
    var pregunta: String

    @Parameter(title: "Respuesta")
    var respuesta: String

    static var parameterSummary: some ParameterSummary { Summary("Decir \(\.$respuesta), respuesta a \(\.$pregunta)") }

    @MainActor
    func perform() async throws -> some IntentResult {
        Orion.compartido.datos.anota(pregunta, respuesta)
        Orion.compartido.emite("datos", "")
        let r = respuesta
        Task { await Orion.compartido.di(r) }
        return .result()
    }
}

/// Para una automatización de Atajos: trae lo nuevo de los demás equipos sin abrir ORION.
struct ActualizarIntent: AppIntent {
    static let title: LocalizedStringResource = "Actualizar la memoria de ORION"
    static let description = IntentDescription("Recibe lo nuevo de tus otros equipos y programa sus avisos, sin abrir la app.")

    @MainActor
    func perform() async throws -> some IntentResult {
        await Orion.compartido.actualiza()
        return .result()
    }
}

struct AtajosOrion: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PreguntarIntent(),
            phrases: ["Pregunta a \(.applicationName)", "Preguntar a \(.applicationName)", "Habla con \(.applicationName)"],
            shortTitle: "Preguntar",
            systemImageName: "circle.hexagongrid"
        )
    }
}
