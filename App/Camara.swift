import AVFoundation
import CoreImage
import UIKit

/// Cámara frontal para los gestos cuando la página no puede abrirla por sí misma.
/// Entrega fotogramas pequeños a la página, dentro de la app; no se guardan.
@MainActor
final class Camara {
    private let alFotograma: (String) -> Void
    private var toma: Toma?

    init(alFotograma: @escaping (String) -> Void) { self.alFotograma = alFotograma }

    func abre() async throws {
        guard toma == nil else { return }
        guard await AVCaptureDevice.requestAccess(for: .video) else { throw Fallo("not-allowed|Falta permiso para la cámara. Actívalo en Ajustes, Orión.") }
        let t = Toma { [weak self] s in
            Task { @MainActor in self?.alFotograma(s) }
        }
        guard await t.arranca() else { throw Fallo("dispositivo|La cámara no está disponible.") }
        toma = t
    }

    func para() {
        toma?.detiene()
        toma = nil
    }
}

/// Todo lo de esta clase ocurre en su propia cola.
private final class Toma: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let sesion = AVCaptureSession()
    private let cola = DispatchQueue(label: "es.orion.camara")
    private let contexto = CIContext()
    private let salida = AVCaptureVideoDataOutput()
    private let entrega: @Sendable (String) -> Void
    private var giro: AVCaptureDevice.RotationCoordinator?
    private var ultimo = 0.0

    init(entrega: @escaping @Sendable (String) -> Void) { self.entrega = entrega }

    func arranca() async -> Bool {
        await withCheckedContinuation { k in
            cola.async {
                guard let d = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
                      let e = try? AVCaptureDeviceInput(device: d) else { k.resume(returning: false); return }
                self.sesion.beginConfiguration()
                // El audio de la app lo lleva otro motor: la cámara no debe tocar su sesión.
                self.sesion.automaticallyConfiguresApplicationAudioSession = false
                if self.sesion.canSetSessionPreset(.vga640x480) { self.sesion.sessionPreset = .vga640x480 }
                guard self.sesion.canAddInput(e), self.sesion.canAddOutput(self.salida) else {
                    self.sesion.commitConfiguration()
                    k.resume(returning: false)
                    return
                }
                self.sesion.addInput(e)
                self.sesion.addOutput(self.salida)
                self.salida.alwaysDiscardsLateVideoFrames = true
                self.salida.setSampleBufferDelegate(self, queue: self.cola)
                // Sin espejo: la página lo aplica, igual que con la cámara del navegador.
                if let c = self.salida.connection(with: .video), c.isVideoMirroringSupported {
                    c.automaticallyAdjustsVideoMirroring = false
                    c.isVideoMirrored = false
                }
                self.sesion.commitConfiguration()
                self.giro = AVCaptureDevice.RotationCoordinator(device: d, previewLayer: nil)
                self.sesion.startRunning()
                k.resume(returning: self.sesion.isRunning)
            }
        }
    }

    func detiene() {
        cola.async {
            self.salida.setSampleBufferDelegate(nil, queue: nil)
            self.sesion.stopRunning()
        }
    }

    func captureOutput(_ o: AVCaptureOutput, didOutput b: CMSampleBuffer, from c: AVCaptureConnection) {
        if let a = giro?.videoRotationAngleForHorizonLevelCapture, c.videoRotationAngle != a, c.isVideoRotationAngleSupported(a) { c.videoRotationAngle = a }
        let t = CMSampleBufferGetPresentationTimeStamp(b).seconds
        guard t - ultimo > 0.055, let p = CMSampleBufferGetImageBuffer(b) else { return }
        ultimo = t
        let i = CIImage(cvPixelBuffer: p)
        let f = 512 / max(1, i.extent.width)
        guard let d = contexto.jpegRepresentation(of: i.transformed(by: CGAffineTransform(scaleX: f, y: f)), colorSpace: CGColorSpaceCreateDeviceRGB(), options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.6]) else { return }
        entrega(d.base64EncodedString())
    }
}
