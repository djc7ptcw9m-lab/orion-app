import SwiftUI
import UniformTypeIdentifiers

private let azul = Color(red: 0.42, green: 0.77, blue: 1)
private let suave = Color(red: 0.56, green: 0.7, blue: 0.84)

struct Principal: View {
    @ObservedObject var orion: Orion
    @State private var escrito = ""
    @State private var ajustes = false
    @State private var registro = false
    @Environment(\.scenePhase) private var fase
    @FocusState private var foco: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()
            EscenaVista(escena: orion.escena).ignoresSafeArea()
            VStack(spacing: 10) {
                if orion.controles { controles }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onChange(of: orion.controles) { _, v in orion.escena.sube(v ? 110 : 0) }
        .onChange(of: fase) { _, f in orion.cambia(f) }
        .sheet(isPresented: $registro) { RegistroVista(almacen: orion.almacen) }
        .sheet(isPresented: $ajustes) { AjustesVista(orion: orion, almacen: orion.almacen) }
        .overlay { if !orion.abierto { cerradura } }
        .task { await orion.desbloquear() }
    }

    private var cerradura: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 24) {
                Text("Orión").font(.system(size: 40, weight: .ultraLight)).foregroundStyle(.white)
                Button("Soy yo") { Task { await orion.desbloquear() } }
                    .font(.system(size: 20, weight: .light)).foregroundStyle(azul).frame(minHeight: 48)
            }
        }
    }

    private var controles: some View {
        VStack(spacing: 4) {
            HStack(spacing: 22) {
                Button(orion.escuchando ? "Dejar de escuchar" : "Escuchar") {
                    if orion.escuchando { orion.apagar() } else { Task { await orion.encender() } }
                }
                Button("Red") { registro = true }
                Button("Ajustes") {
                    Task { if await orion.identificar("Cambiar los ajustes") { ajustes = true } }
                }
                Spacer()
            }
            .font(.system(size: 16, weight: .light))
            .foregroundStyle(suave)
            .frame(minHeight: 44)
            HStack {
                TextField("Escribe aquí", text: $escrito)
                    .focused($foco)
                    .submitLabel(.send)
                    .onSubmit(enviar)
                    .font(.system(size: 20, weight: .light))
                Button("Enviar", action: enviar).foregroundStyle(azul)
            }
            .frame(minHeight: 48)
            Rectangle()
                .fill(LinearGradient(colors: [.clear, azul, azul.opacity(0.4), .clear], startPoint: .leading, endPoint: .trailing))
                .frame(height: 1)
        }
        .frame(maxWidth: 900)
    }

    private func enviar() {
        let t = escrito.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        escrito = ""
        foco = false
        withAnimation { orion.controles = false }
        Task { await orion.atender(t) }
    }
}

struct AjustesVista: View {
    @ObservedObject var orion: Orion
    @ObservedObject var almacen: Almacen
    @Environment(\.dismiss) private var cerrar
    @State private var importa = false
    @State private var mensaje = ""
    @State private var cuando = ""
    @State private var hacer = ""

    var body: some View {
        NavigationStack {
            Form {
                seccionCaracter
                seccionVoz
                seccionEscucha
                seccionSeguridad
                seccionReglas
                seccionMemoria
            }
            .navigationTitle("Ajustes")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { cerrar() } } }
            .fileImporter(isPresented: $importa, allowedContentTypes: [.json]) { r in
                do {
                    let n = try almacen.importar(try r.get())
                    mensaje = "Recuperados: \(n)"
                } catch { mensaje = error.localizedDescription }
            }
        }
        .preferredColorScheme(.dark)
        .tint(azul)
    }

    private var seccionCaracter: some View {
        Section("Carácter") {
            TextField("Nombre y frase de activación", text: $almacen.ajustes.nombre)
            TextField("Cómo debe dirigirse a ti", text: $almacen.ajustes.trato)
            TextField("Ciudad", text: $almacen.ajustes.ciudad)
            TextField("Temas de noticias", text: $almacen.ajustes.temas)
            Toggle("Tutearme", isOn: $almacen.ajustes.tuteo)
            Toggle("Frases épicas en los grandes momentos", isOn: $almacen.ajustes.epico)
            Picker("Ironía", selection: $almacen.ajustes.ironia) {
                ForEach(["nada", "discreta", "habitual", "afilada"], id: \.self) { Text($0.capitalized).tag($0) }
            }
            Picker("Respuestas", selection: $almacen.ajustes.extension_) {
                ForEach(["breve", "normal", "amplio"], id: \.self) { Text($0.capitalized).tag($0) }
            }
            TextField("Lo que debe saber de ti", text: $almacen.ajustes.notas, axis: .vertical).lineLimit(2...8)
        }
    }

    private var seccionVoz: some View {
        Section {
            deslizador("Toque robótico", $almacen.ajustes.robot, 0...1)
            deslizador("Tono, de grave a natural", $almacen.ajustes.tono, 0.84...1)
            deslizador("Velocidad", $almacen.ajustes.velocidad, 0.7...1.3)
            Button("Probar voz") { Task { await orion.probarVoz() } }
        } header: { Text("Voz") } footer: { Text("Voz propia de ORION, dentro de la app. No usa Siri ni internet.") }
    }

    private var seccionEscucha: some View {
        Section("Escucha") {
            Toggle("Escuchar al abrir", isOn: $almacen.ajustes.escucharAlAbrir)
            Toggle("Mantener la pantalla encendida", isOn: $almacen.ajustes.pantallaEncendida)
            deslizador("Silencio antes de responder", $almacen.ajustes.pausa, 0.8...3)
            deslizador("Segundos atento tras contestar", $almacen.ajustes.atencion, 8...30)
        }
    }

    private var seccionSeguridad: some View {
        Section {
            Toggle("Pedir Face ID al abrir", isOn: $almacen.ajustes.pedirCara)
            Toggle("Usar mi memoria al preguntar a Claude", isOn: $almacen.ajustes.usarMemoria)
            Toggle("Incluir también lo del trabajo", isOn: $almacen.ajustes.usarTrabajo)
                .disabled(!almacen.ajustes.usarMemoria)
        } header: { Text("Seguridad") } footer: { Text("Los ajustes siempre piden Face ID o el código. Con cada pregunta, Claude recibe solo los recuerdos relacionados con ella.") }
    }

    private var seccionReglas: some View {
        Section("Reglas") {
            ForEach(almacen.reglas) { r in
                VStack(alignment: .leading) {
                    Text(r.cuando)
                    Text(r.hacer).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .onDelete { almacen.reglas.remove(atOffsets: $0) }
            TextField("Cuándo", text: $cuando)
            TextField("Qué debe hacer", text: $hacer)
            Button("Añadir regla") {
                almacen.reglas.append(Regla(cuando: cuando, hacer: hacer))
                cuando = ""
                hacer = ""
            }
            .disabled(cuando.isEmpty || hacer.isEmpty)
        }
    }

    private var seccionMemoria: some View {
        Section {
            ForEach(almacen.recuerdos) { r in
                VStack(alignment: .leading) {
                    Text(r.texto)
                    Text(r.categoria).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .onDelete { almacen.recuerdos.remove(atOffsets: $0) }
            Button("Recuperar copia de la versión web") { importa = true }
            if !mensaje.isEmpty { Text(mensaje).foregroundStyle(.secondary) }
        } header: { Text("Memoria") } footer: { Text("Desliza un recuerdo para borrarlo.") }
    }

    private func deslizador(_ t: String, _ v: Binding<Double>, _ r: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading) {
            Text(t)
            Slider(value: v, in: r).accessibilityLabel(t)
        }
    }
}
