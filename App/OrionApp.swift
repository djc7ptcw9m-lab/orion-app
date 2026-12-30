import SwiftUI

@main
struct OrionApp: App {
    @StateObject private var orion = Orion.compartido
    @Environment(\.scenePhase) private var fase

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(uiColor: UIColor { $0.userInterfaceStyle == .light
                        ? UIColor(red: 0.87, green: 0.90, blue: 0.92, alpha: 1)
                        : UIColor(red: 0.03, green: 0.055, blue: 0.082, alpha: 1) }).ignoresSafeArea()
                PaginaVista(pagina: orion.pagina)
                Anfitrion().frame(width: 0, height: 0).allowsHitTesting(false)
                if !orion.abierto { cerradura }
            }
            .preferredColorScheme(orion.tono)
            .task { await orion.desbloquear() }
            .onOpenURL { orion.vuelve($0) }
            .onChange(of: fase) { _, f in orion.cambia(f) }
        }
        .backgroundTask(.appRefresh(Orion.turno)) { _ = await Orion.compartido.actualiza() }
    }

    private var cerradura: some View {
        ZStack {
            Color(red: 0.03, green: 0.055, blue: 0.082).ignoresSafeArea()
            VStack(spacing: 28) {
                Text("O.R.I.O.N.").font(.system(size: 34, weight: .light)).tracking(6).foregroundStyle(.white)
                Button("Entrar") { Task { await orion.desbloquear() } }
                    .font(.system(size: 20))
                    .foregroundStyle(Color(red: 0.24, green: 0.72, blue: 0.8))
                    .frame(minWidth: 120, minHeight: 48)
            }
        }
    }
}
