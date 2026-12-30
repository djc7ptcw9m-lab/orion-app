import AppIntents
import UniformTypeIdentifiers
import Vision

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

/// Tras «Hacer captura de pantalla»: lee lo que hay en cualquier app y responde con la voz de ORION, sin salir de ella.
struct PantallaIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Preguntar a ORION por la pantalla"
    static let description = IntentDescription("Lee el texto de una captura en el propio dispositivo y responde a lo que preguntes sobre ella.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Captura", supportedContentTypes: [.image])
    var captura: IntentFile

    @Parameter(title: "Pregunta", requestValueDialog: "Dígame.")
    var pregunta: String

    static var parameterSummary: some ParameterSummary { Summary("Preguntar \(\.$pregunta) sobre \(\.$captura)") }

    @MainActor
    private func contesta() async -> String {
        do {
            var lector = RecognizeTextRequest()
            lector.recognitionLanguages = [Locale.Language(identifier: "es-ES"), Locale.Language(identifier: "en-US")]
            lector.usesLanguageCorrection = true
            let texto = try await lector.perform(on: captura.data).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
            guard texto.count > 2 else { return "No he podido leer texto en la pantalla." }
            return try await Orion.compartido.responde(pregunta, pantalla: texto)
        } catch {
            return error.localizedDescription.components(separatedBy: "|").last ?? "No he podido leer la pantalla."
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let r = await contesta()
        Task { await Orion.compartido.di(r) }
        return .result(value: r)
    }
}

/// Va dentro de un atajo que se inicia al abrir ORION: se queda a la espera y entrega la siguiente pregunta para Claude.
struct EsperarIntent: AppIntent {
    static let title: LocalizedStringResource = "Esperar pregunta de ORION"
    static let description = IntentDescription("Espera a que ORION necesite a Claude y devuelve la pregunta. Devuelve FIN si ORION ya no está a la vista.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: await Orion.compartido.esperaEncargo())
    }
}

/// Devuelve a ORION lo que ha respondido Claude, sin enseñar nada fuera.
struct EntregarIntent: AppIntent {
    static let title: LocalizedStringResource = "Entregar respuesta a ORION"
    static let description = IntentDescription("Pasa a ORION la respuesta de «Preguntar a Claude».")

    @Parameter(title: "Respuesta")
    var respuesta: String

    static var parameterSummary: some ParameterSummary { Summary("Entregar \(\.$respuesta) a ORION") }

    @MainActor
    func perform() async throws -> some IntentResult {
        Orion.compartido.entrega(respuesta)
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
        AppShortcut(
            intent: EscucharIntent(),
            phrases: ["Abre \(.applicationName) a la escucha", "Escúchame \(.applicationName)"],
            shortTitle: "Escuchar",
            systemImageName: "waveform"
        )
        AppShortcut(
            intent: InformeIntent(),
            phrases: ["Informe del día de \(.applicationName)", "Informe de \(.applicationName)"],
            shortTitle: "Informe del día",
            systemImageName: "text.alignleft"
        )
    }
}
