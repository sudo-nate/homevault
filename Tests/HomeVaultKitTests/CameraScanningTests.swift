import Testing
@testable import HomeVaultKit

@Test("A denied camera asks to enable access before showing a preview")
func cameraPermission() {
    #expect(CameraViewState.resolve(access: .denied, code: "12345678") == .permissionRequired)
    #expect(CameraViewState.resolve(access: .notDetermined, code: nil) == .permissionRequired)
}

@Test("An authorized camera shows looking until a code is read")
func cameraLooking() {
    #expect(CameraViewState.resolve(access: .authorized, code: nil) == .looking)
    #expect(CameraViewState.resolve(access: .authorized, code: "12345678") == .found("12345678"))
}

@Test("A scanned payload uses the typed-code parser")
func scannedPayloadUsesSameParser() {
    let scanned = ScannedCode.normalize("12345678")
    let typed = SetupCodeParser.parse("1234-5678")
    #expect(scanned == typed)
    #expect(scanned?.payload == "X-HM://12345678")
}
