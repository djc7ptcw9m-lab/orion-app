import AVFoundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WebKit

struct PaginaVista: UIViewRepresentable {
    let pagina: Pagina
    func makeUIView(context: Context) -> WKWebView { pagina.web }
    func updateUIView(_ v: WKWebView, context: Context) {}
}

/// La interfaz de ORION, servida desde dentro de la app con el esquema «orion-app».
@MainActor
final class Pagina: NSObject {
    let web: WKWebView
    /// La página de la pantalla externa solo muestra: no escribe, no escucha y no consulta.
    let externa: Bool
    private weak var orion: Orion?
    private var alGuardar: CheckedContinuation<Bool, Never>?
    private var alElegir: CheckedContinuation<URL?, Never>?

    init(orion: Orion, externa: Bool = false) {
        self.orion = orion
        self.externa = externa
        // WebKit solo ofrece la cámara a la página si la app ha consultado antes el permiso.
        _ = AVCaptureDevice.authorizationStatus(for: .video)
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(Archivos(), forURLScheme: "orion-app")
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        web = WKWebView(frame: .zero, configuration: c)
        super.init()
        c.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "orion")
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.navigationDelegate = self
        web.uiDelegate = self
        web.load(URLRequest(url: URL(string: "orion-app://localhost/index.html" + (externa ? "#pantalla" : ""))!))
    }

    var arriba: UIViewController? {
        var v = web.window?.rootViewController
        while let p = v?.presentedViewController { v = p }
        return v
    }

    func guarda(_ d: Data, nombre: String) async -> Bool {
        let limpio = nombre.replacingOccurrences(of: "/", with: "-")
        let u = FileManager.default.temporaryDirectory.appending(path: limpio.isEmpty ? "documento" : limpio)
        guard alGuardar == nil, let v = arriba, (try? d.write(to: u, options: .atomic)) != nil else { return false }
        let bien = await withCheckedContinuation { (k: CheckedContinuation<Bool, Never>) in
            alGuardar = k
            let p = UIDocumentPickerViewController(forExporting: [u], asCopy: true)
            p.delegate = self
            v.present(p, animated: true)
        }
        try? FileManager.default.removeItem(at: u)
        return bien
    }

    func eligeCarpeta() async -> URL? {
        guard alElegir == nil, alGuardar == nil, let v = arriba else { return nil }
        return await withCheckedContinuation { (k: CheckedContinuation<URL?, Never>) in
            alElegir = k
            let p = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
            p.delegate = self
            v.present(p, animated: true)
        }
    }

    private func elige(_ u: URL?) {
        let k = alElegir
        alElegir = nil
        k?.resume(returning: u)
    }

    private func acaba(_ b: Bool) {
        let k = alGuardar
        alGuardar = nil
        k?.resume(returning: b)
    }

    private func fuera(_ u: URL) {
        let s = u.scheme?.lowercased() ?? ""
        if ["about", "blob", "data", "file", "javascript", "orion-app"].contains(s) { return }
        UIApplication.shared.open(s == "app-settings" ? URL(string: UIApplication.openSettingsURLString)! : u)
    }
}

extension Pagina: WKScriptMessageHandlerWithReply {
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage, replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void) {
        // Solo atiende a la propia página, no a nada que se cargue dentro de ella.
        guard m.frameInfo.isMainFrame, m.frameInfo.securityOrigin.protocol == "orion-app", let b = m.body as? [String: Any], let orion else {
            replyHandler(nil, "dispositivo|No permitido.")
            return
        }
        Task { @MainActor in
            do { replyHandler(try await orion.atiende(b, de: self), nil) } catch { replyHandler(nil, error.localizedDescription) }
        }
    }
}

extension Pagina: WKNavigationDelegate, WKUIDelegate {
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        guard let u = a.request.url else { decisionHandler(.cancel); return }
        if u.scheme == "orion-app" { decisionHandler(.allow); return }
        if a.targetFrame?.isMainFrame ?? true { fuera(u) }
        decisionHandler(.cancel)
    }

    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        if externa { return }
        orion?.paginaLista()
    }

    /// La cámara solo se concede a la página propia y sin micrófono: la voz va por la parte nativa.
    func webView(_ w: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void) {
        decisionHandler(!externa && frame.isMainFrame && origin.protocol == "orion-app" && type == .camera ? .grant : .deny)
    }

    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }

    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        if let u = a.request.url { fuera(u) }
        return nil
    }
}

extension Pagina: UIDocumentPickerDelegate {
    func documentPicker(_ c: UIDocumentPickerViewController, didPickDocumentsAt u: [URL]) {
        if alElegir != nil { elige(u.first) } else { acaba(true) }
    }
    func documentPickerWasCancelled(_ c: UIDocumentPickerViewController) {
        if alElegir != nil { elige(nil) } else { acaba(false) }
    }
}

/// Entrega los archivos de la carpeta Web de la app.
final class Archivos: NSObject, WKURLSchemeHandler {
    private let raiz = Bundle.main.bundleURL.appending(path: "Web", directoryHint: .isDirectory).standardizedFileURL
    private let tipos = ["html": "text/html", "js": "text/javascript", "css": "text/css", "json": "application/json", "woff2": "font/woff2", "png": "image/png", "wasm": "application/wasm", "txt": "text/plain"]

    func webView(_ w: WKWebView, start t: WKURLSchemeTask) {
        guard let u = t.request.url else { return }
        let f = raiz.appending(path: String(u.path.drop { $0 == "/" })).standardizedFileURL
        guard f.path.hasPrefix(raiz.path), let d = try? Data(contentsOf: f) else {
            t.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let tipo = tipos[f.pathExtension] ?? "application/octet-stream"
        let h = ["Content-Type": tipo.hasPrefix("text") ? tipo + "; charset=utf-8" : tipo, "Content-Length": "\(d.count)", "Cache-Control": "no-store"]
        t.didReceive(HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: h)!)
        t.didReceive(d)
        t.didFinish()
    }

    func webView(_ w: WKWebView, stop t: WKURLSchemeTask) {}
}
