import AppKit

/// Edit > Copy already owns Command-C, and SwiftUI drops the key equivalent of
/// a second command with the same shortcut. This monitor handles Command-C for
/// a selected accessory when no text field has focus, so the standard Copy
/// still works while editing.
@MainActor
final class AppKeyMonitor {
    static let shared = AppKeyMonitor()

    var onCopy: (() -> Bool)?
    private var monitor: Any?

    func install() {
        guard monitor == nil else { return }
        // A local monitor is delivered on the main run loop. The closure is
        // explicitly @Sendable so Swift 6 does not implicitly capture isolation.
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { @Sendable event in
            let held = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                .subtracting([.numericPad, .function, .capsLock])
            guard event.charactersIgnoringModifiers?.lowercased() == "c",
                  held.contains(.command), !held.contains(.shift) else { return event }
            let handled = MainActor.assumeIsolated { () -> Bool in
                let responder = NSApp.keyWindow?.firstResponder
                if responder is NSText || responder is NSTextView { return false }
                return Self.shared.onCopy?() ?? false
            }
            return handled ? nil : event
        }
    }
}
