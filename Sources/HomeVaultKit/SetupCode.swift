import Foundation

/// A pairing code in its canonical form. Knowledge here is pure data, so it
/// can be unit tested without launching the app.
public struct SetupCode: Sendable, Equatable {
    public enum Kind: String, Sendable {
        case homeKit
        case matter
    }

    public let kind: Kind
    /// `1234-5678` for HomeKit, or `MT:<payload>` for Matter.
    public let value: String

    /// The exact string a phone needs to pair the accessory.
    public var payload: String {
        switch kind {
        case .homeKit:
            "X-HM://" + value.filter(\.isNumber)
        case .matter:
            value
        }
    }

    /// HomeKit codes read as two rows of four, like a physical setup plaque.
    public var display: String {
        switch kind {
        case .homeKit:
            let digits = value.filter(\.isNumber)
            return String(digits.prefix(4)) + "\n" + String(digits.dropFirst(4))
        case .matter:
            return value
        }
    }
}

/// Turns what a person typed into a code the app can store and scan.
public enum SetupCodeParser {
    public static let invalidMessage = "Enter an 8-digit HomeKit code or Matter code."

    /// Returns nil for anything the app cannot encode as a scannable code.
    public static func parse(_ raw: String) -> SetupCode? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.uppercased().hasPrefix("MT:") {
            let payload = String(trimmed.dropFirst(3))
            guard payload.count >= 3, payload.allSatisfy({ $0.isLetter || $0.isNumber }) else { return nil }
            return SetupCode(kind: .matter, value: "MT:" + payload.uppercased())
        }
        guard trimmed.allSatisfy({ $0.isNumber || $0 == "-" || $0 == " " }) else { return nil }
        let digits = trimmed.filter(\.isNumber)
        guard digits.count == 8 else { return nil }
        return SetupCode(kind: .homeKit, value: String(digits.prefix(4)) + "-" + String(digits.dropFirst(4)))
    }
}
