import SwiftUI

@main
struct OrionApp: App {
    var body: some Scene {
        WindowGroup {
            Principal(orion: Orion.compartido)
                .onOpenURL { Orion.compartido.vuelve($0) }
        }
    }
}
