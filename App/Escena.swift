import SwiftUI
import WebKit

/// La esfera y las constelaciones: el mismo dibujo de la versión web, dentro de la app.
@MainActor
final class Escena: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    var alTocar: ((String) -> Void)?
    let vista: WKWebView
    private var lista = false
    private var cola: [String] = []

    override init() {
        let c = WKWebViewConfiguration()
        vista = WKWebView(frame: .zero, configuration: c)
        super.init()
        vista.configuration.userContentController.add(self, name: "orion")
        vista.navigationDelegate = self
        vista.isOpaque = false
        vista.backgroundColor = .black
        vista.scrollView.isScrollEnabled = false
        vista.scrollView.contentInsetAdjustmentBehavior = .never
        cargar()
    }

    private func cargar() {
        lista = false
        guard let u = Bundle.main.url(forResource: "escena", withExtension: "html") else { return }
        vista.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent())
    }

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard let s = m.body as? String else { return }
        if s == "lista" {
            lista = true
            cola.forEach { vista.evaluateJavaScript($0) }
            cola = []
        } else {
            alTocar?(s)
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { cargar() }

    private func js(_ f: String, _ a: [Any], guardar: Bool = true) {
        guard let d = try? JSONSerialization.data(withJSONObject: a), let s = String(data: d, encoding: .utf8) else { return }
        let orden = "orion.\(f)(...\(s))"
        if lista { vista.evaluateJavaScript(orden) } else if guardar, cola.count < 20 { cola.append(orden) }
    }

    func estado(_ s: String) { js("estado", [s]) }
    func nivel(_ v: Float) { js("nivel", [Double(v)], guardar: false) }
    func oido() { js("oido", [], guardar: false) }
    func tema(_ t: String) { js("tema", [t]) }
    func aviso(_ t: String) { js("aviso", [t]) }
    func sube(_ p: Double) { js("sube", [p]) }
    func texto(_ y: String, _ t: String) { js("texto", [y, t, 25000]) }
}

struct EscenaVista: UIViewRepresentable {
    let escena: Escena
    func makeUIView(context: Context) -> WKWebView { escena.vista }
    func updateUIView(_ v: WKWebView, context: Context) {}
}
