import AppKit
import CoreImage
import HomeVaultKit
import SwiftUI

/// Draws a real QR code with Core Image. No third-party dependency, and the
/// payload is the exact string a phone needs to pair the accessory.
enum QRCodeRenderer {
    static func image(for payload: String, pixels: CGFloat = 264) -> NSImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(payload.utf8), forKey: "inputMessage")
        filter.setValue("H", forKey: "inputCorrectionLevel")
        guard let code = filter.outputImage else { return nil }

        // CIQRCodeGenerator has a transparent background. Composite over white
        // so a scan target stays black-on-white in Dark Mode too.
        let white = CIImage(color: CIColor.white).cropped(to: code.extent)
        let onWhite = code.composited(over: white)
        let scale = max(1, Int(ceil(pixels / onWhite.extent.width)))
        let scaled = onWhite.transformed(by: CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale)))
        guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        // Keep the view's pixel size: SwiftUI draws it with .interpolation(.none).
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }
}

/// The high-contrast white plaque from the reference app. White here is a
/// scan target, not chrome, so it deliberately stays white in both modes.
struct SetupCodePlaque: View {
    let code: String
    var compact = false

    private var parsed: SetupCode? { SetupCodeParser.parse(code) }
    private var side: CGFloat { compact ? 96 : 140 }

    var body: some View {
        VStack(spacing: Space.sm) {
            Text(parsed?.display ?? "0000\n0000")
                .font(.system(compact ? .callout : .title3, design: .monospaced, weight: .bold))
                .multilineTextAlignment(.center)
                .foregroundStyle(.black) // scan target: fixed black on fixed white
            if let image = QRCodeRenderer.image(for: parsed?.payload ?? "X-HM://00000000") {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(width: side, height: side)
            }
        }
        .padding(compact ? Space.sm : Space.md)
        .background(.white, in: RoundedRectangle(cornerRadius: Space.sm, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Setup code plaque, \(parsed?.value ?? "no code yet")")
    }
}
