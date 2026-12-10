import Foundation

/// The categories a person can assign to an accessory. Stored as the raw
/// value so an existing database keeps loading when the list grows.
public enum AccessoryCategory: String, CaseIterable, Sendable, Identifiable {
    case none = "No Category"
    case light = "Light"
    case lightBulb = "Light Bulb"
    case outlet = "Outlet"
    case wallSwitch = "Switch"
    case sensor = "Sensor"
    case tv = "TV"
    case bridge = "Bridge"
    case thermostat = "Thermostat"
    case camera = "Camera"
    case lock = "Lock"
    case other = "Other"

    public var id: String { rawValue }

    /// SF Symbol used in lists, pickers, and the detail pane.
    public var symbol: String {
        switch self {
        case .none, .other: "square.grid.3x3"
        case .light, .lightBulb: "lightbulb"
        case .outlet: "powerplug"
        case .wallSwitch: "switch.2"
        case .sensor: "waveform.path.ecg"
        case .tv: "tv"
        case .bridge: "network"
        case .thermostat: "thermometer"
        case .camera: "camera"
        case .lock: "lock"
        }
    }

    /// Unknown values from an older database fall back to No Category.
    public static func from(_ raw: String) -> AccessoryCategory {
        Self.allCases.first { $0.rawValue == raw } ?? .none
    }
}
