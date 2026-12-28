import SwiftUI
import UIKit
import WebKit

/// Pantalla externa por cable o AirPlay. ORION aparece en ella a pantalla completa cuando se le pide, sin estar abierto allí.
/// iPadOS solo la ofrece con la duplicación de pantalla; en el modo ampliado la coloca la persona.
@MainActor
final class PantallaExterna {
    static let compartida = PantallaExterna()
    private(set) var pagina: Pagina?
    private var registro: Any?

    var disponible: Bool {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *), let r = registro as? UISceneAccessoryRegistration { return r.isAvailable || UIScreen.screens.count > 1 }
        #endif
        return false
    }

    /// Se registra desactivado: hasta que se pide, la pantalla externa sigue mostrando el iPad.
    func registra(en v: UIViewController) {
        #if compiler(>=6.4)
        guard #available(iOS 27.0, *), registro == nil else { return }
        let c = UISceneConfiguration()
        c.delegateClass = EscenaExterna.self
        let r = v.registerSceneAccessory(.externalNonInteractive(sceneConfiguration: c))
        r.isEnabled = false
        registro = r
        #endif
    }

    func abre() throws {
        guard disponible else { throw Fallo("dispositivo|No hay una pantalla externa en modo duplicado. Conéctala y desactiva el modo ampliado.") }
        activa(true)
    }

    func cierra() { activa(false) }

    private func activa(_ si: Bool) {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) { (registro as? UISceneAccessoryRegistration)?.isEnabled = si }
        #endif
    }

    fileprivate func conecta(_ p: Pagina?) { pagina = p }
}

/// Escena que el sistema crea en la pantalla externa.
final class EscenaExterna: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let s = scene as? UIWindowScene else { return }
        let p = Pagina(orion: Orion.compartido, externa: true)
        let v = UIViewController()
        v.view.backgroundColor = UIColor(red: 0.03, green: 0.055, blue: 0.082, alpha: 1)
        p.web.translatesAutoresizingMaskIntoConstraints = false
        v.view.addSubview(p.web)
        NSLayoutConstraint.activate([
            p.web.topAnchor.constraint(equalTo: v.view.topAnchor),
            p.web.bottomAnchor.constraint(equalTo: v.view.bottomAnchor),
            p.web.leadingAnchor.constraint(equalTo: v.view.leadingAnchor),
            p.web.trailingAnchor.constraint(equalTo: v.view.trailingAnchor)
        ])
        let w = UIWindow(windowScene: s)
        w.rootViewController = v
        w.isHidden = false
        window = w
        PantallaExterna.compartida.conecta(p)
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        window = nil
        PantallaExterna.compartida.conecta(nil)
    }
}

/// Controlador invisible de la ventana principal: a él se asocia la pantalla externa.
struct Anfitrion: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController { Controlador() }
    func updateUIViewController(_ v: UIViewController, context: Context) {}

    final class Controlador: UIViewController {
        override func viewDidLoad() {
            super.viewDidLoad()
            view.isUserInteractionEnabled = false
            PantallaExterna.compartida.registra(en: self)
        }
    }
}
