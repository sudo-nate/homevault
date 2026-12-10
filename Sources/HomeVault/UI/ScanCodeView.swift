import AVFoundation
import AppKit
import HomeVaultKit
import Observation
import SwiftUI

/// Camera permission state. `APP_CAMERA_ACCESS` pins a state for tests and
/// snapshots, so no capture device is touched during those runs.
@Observable
@MainActor
final class CameraScannerService {
    enum Mode: String {
        case live, granted, denied

        static var fromEnvironment: Mode {
            Mode(rawValue: ProcessInfo.processInfo.environment["APP_CAMERA_ACCESS"] ?? "") ?? .live
        }
    }

    private(set) var access: CameraAccessStatus = .notDetermined
    private(set) var lastCode: String?
    private let mode: Mode

    init(mode: Mode = .fromEnvironment) { self.mode = mode }

    func start() {
        switch mode {
        case .live:
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized:
                access = .authorized
            case .denied, .restricted:
                access = .denied
            case .notDetermined:
                Task { @MainActor in
                    let granted = await AVCaptureDevice.requestAccess(for: .video)
                    access = granted ? .authorized : .denied
                }
            @unknown default:
                access = .denied
            }
        case .granted:
            access = .authorized
        case .denied:
            access = .denied
        }
    }

    func found(_ code: String) { lastCode = code }

    func setTestState(access: CameraAccessStatus, code: String? = nil) {
        guard mode != .live else { return }
        self.access = access
        lastCode = code
    }
}

/// The inside of the editor sheet while scanning. It replaces the form rather
/// than opening a second sheet on top of it.
struct ScanCodeView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var service = CameraScannerService()
    let onFound: (String) -> Void
    let onCancel: () -> Void

    private static let cameraPrivacyURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera"
    )!

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { onCancel() }
                Spacer()
                Text("Scan with Camera")
                    .font(.headline)
                Spacer()
                Text("")
                    .frame(width: 60)
            }
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.sm)

            switch CameraViewState.resolve(access: service.access, code: service.lastCode) {
            case .permissionRequired:
                ContentUnavailableView {
                    Label("Enable Camera Access", systemImage: "camera")
                } description: {
                    Text("Allow Camera Access to scan a code, or type it instead.")
                } actions: {
                    Link("Open Settings", destination: Self.cameraPrivacyURL)
                    Button("Type Code") { onCancel() }
                }
            case .found(let code):
                VStack(spacing: Space.lg) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(Palette.accentText)
                    Text("Code found")
                        .font(.headline)
                    Text(ScannedCode.normalize(code)?.value ?? code)
                        .font(.system(.title3, design: .monospaced))
                    Button("Use Code") {
                        onFound(code)
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                }
            case .looking, .starting:
                CameraPreview { code in service.found(code) }
                    .overlay(alignment: .bottom) {
                        Text("Looking for a QR code…")
                            .font(.caption)
                            .padding(.horizontal, Space.sm)
                            .padding(.vertical, Space.xs)
                            .background(.regularMaterial, in: Capsule())
                            .padding(.bottom, Space.lg)
                    }
            }
        }
        .frame(width: 560, height: 480)
        .noInitialFocus()
        .task { service.start() }
    }
}

/// AppKit bridge for a live QR preview. AVMetadataOutput decodes QR codes;
/// the callback hops to the main actor before touching SwiftUI state.
private struct CameraPreview: NSViewRepresentable {
    let onCode: (String) -> Void

    func makeNSView(context: Context) -> PreviewView {
        PreviewView(onCode: onCode)
    }

    func updateNSView(_ view: PreviewView, context: Context) {}

    @MainActor
    final class PreviewView: NSView, AVCaptureMetadataOutputObjectsDelegate {
        private let session = AVCaptureSession()
        private let onCode: (String) -> Void
        private var started = false

        init(onCode: @escaping (String) -> Void) {
            self.onCode = onCode
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil { start() } else { stop() }
        }

        private func start() {
            guard !started, AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return }
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device) else { return }
            session.addInput(input)
            let output = AVCaptureMetadataOutput()
            output.setMetadataObjectsDelegate(self, queue: .main)
            session.addOutput(output)
            output.metadataObjectTypes = [.qr]
            wantsLayer = true
            let layer = AVCaptureVideoPreviewLayer(session: session)
            layer.frame = bounds
            layer.videoGravity = .resizeAspectFill
            self.layer = layer
            session.startRunning()
            started = true
        }

        private func stop() {
            guard started else { return }
            session.stopRunning()
            started = false
        }

        // The delegate queue is .main, so this callback stays on the actor.
        @MainActor
        func metadataOutput(_ output: AVCaptureMetadataOutput,
                            didOutput metadataObjects: [AVMetadataObject],
                            from connection: AVCaptureConnection) {
            guard let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
                  let value = object.stringValue else { return }
            onCode(value)
        }
    }
}
