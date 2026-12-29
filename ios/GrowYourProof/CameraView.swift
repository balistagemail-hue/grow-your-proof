import AVFoundation
import SwiftUI

/// The camera, reporting every QR code it sees while `active`.
struct CameraView: UIViewControllerRepresentable {
    var active: Bool
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> CameraController { CameraController() }

    func updateUIViewController(_ controller: CameraController, context: Context) {
        controller.onCode = onCode
        controller.active = active
    }
}

final class CameraController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    var active = true
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "camera")
    private lazy var preview = AVCaptureVideoPreviewLayer(session: session)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async { granted ? self.setUp() : self.explain("Allow camera access in Settings to scan cards.") }
        }
    }

    private func setUp() {
        guard let camera = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input)
        else { return explain("No camera available.") }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return explain("No camera available.") }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.bounds
        view.layer.addSublayer(preview)
        queue.async { self.session.startRunning() }
    }

    private func explain(_ text: String) {
        let label = UILabel()
        label.text = text
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.frame = view.bounds.insetBy(dx: 24, dy: 24)
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(label)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        queue.async { self.session.stopRunning() }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard active, let code = (objects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
        active = false
        onCode?(code)
    }
}
