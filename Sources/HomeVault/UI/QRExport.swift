import AppKit
import HomeVaultKit
import PDFKit

/// Printable QR sheets. Uses the same QR renderer as the detail pane, so a
/// printed code and an on-screen code are always the same image.
enum QRExport {
    struct ExportError: LocalizedError {
        let errorDescription: String? = "Could not build the QR sheet PDF."
    }

    /// The exact strings a phone needs, in page order.
    static func payloads(for accessories: [Accessory]) -> [String] {
        accessories.compactMap { SetupCodeParser.parse($0.setupCode)?.payload }
    }

    static func pdf(for accessories: [Accessory]) throws -> Data {
        let document = PDFDocument()
        for accessory in accessories {
            guard let page = PDFPage(image: pageImage(for: accessory)) else { throw ExportError() }
            document.insert(page, at: document.pageCount)
        }
        guard let data = document.dataRepresentation() else { throw ExportError() }
        return data
    }

    /// One US-Letter page at 72 pt: name, Home › Room, a 3-inch plaque, and
    /// the formatted code. High contrast on white for printing.
    static func pageImage(for accessory: Accessory) -> NSImage {
        let size = NSSize(width: 612, height: 792)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor.white.setFill()
        NSRect(origin: .zero, size: size).fill()

        let title = NSAttributedString(string: accessory.name, attributes: [
            .font: NSFont.boldSystemFont(ofSize: 28),
            .foregroundColor: NSColor.black,
        ])
        title.draw(at: NSPoint(x: 60, y: 680))

        let detail = NSAttributedString(string: "\(accessory.category)  ·  \(accessory.protocolRaw)", attributes: [
            .font: NSFont.systemFont(ofSize: 14),
            .foregroundColor: NSColor.darkGray,
        ])
        detail.draw(at: NSPoint(x: 60, y: 650))

        let plaque = NSRect(x: 150, y: 300, width: 312, height: 312)
        NSColor.white.setFill()
        NSBezierPath(roundedRect: plaque, xRadius: 12, yRadius: 12).fill()
        NSColor.black.setStroke()
        NSBezierPath(roundedRect: plaque, xRadius: 12, yRadius: 12).stroke()

        let payload = SetupCodeParser.parse(accessory.setupCode)?.payload ?? "X-HM://00000000"
        if let qr = QRCodeRenderer.image(for: payload) {
            qr.draw(in: NSRect(x: 174, y: 324, width: 264, height: 264))
        }

        let code = NSAttributedString(string: SetupCodeParser.parse(accessory.setupCode)?.value ?? "No Setup Code",
                                      attributes: [
            .font: NSFont.systemFont(ofSize: 20, weight: .semibold),
            .foregroundColor: NSColor.black,
        ])
        code.draw(at: NSPoint(x: 60, y: 240))
        image.unlockFocus()
        return image
    }
}
