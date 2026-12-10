import Foundation

public enum CameraAccessStatus: String, Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
}

/// What the scanner sheet says. Pure so the permission and found states can
/// be unit tested without a camera.
public enum CameraViewState: Sendable, Equatable {
    case starting
    case permissionRequired
    case looking
    case found(String)

    public static func resolve(access: CameraAccessStatus, code: String?) -> CameraViewState {
        if access == .denied || access == .notDetermined { return .permissionRequired }
        if let code, !code.isEmpty { return .found(code) }
        return .looking
    }
}

/// Reading a scanned code goes through the same parser as typing, so the
/// plaque, validation message, and QR payload can never disagree.
public enum ScannedCode {
    public static func normalize(_ payload: String) -> SetupCode? {
        SetupCodeParser.parse(payload)
    }
}
