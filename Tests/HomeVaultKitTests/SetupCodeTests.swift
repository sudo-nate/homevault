import Testing
@testable import HomeVaultKit

@Test("HomeKit codes normalize to four by four")
func normalizesHomeKit() {
    let code = SetupCodeParser.parse("1234 5678")
    #expect(code?.kind == .homeKit)
    #expect(code?.value == "1234-5678")
    #expect(code?.payload == "X-HM://12345678")
    #expect(code?.display == "1234\n5678")
}

@Test("HomeKit codes accept an existing dash")
func acceptsDashedCode() throws {
    let code = try #require(SetupCodeParser.parse("1234-5678"))
    #expect(code.value == "1234-5678")
}

@Test("Matter payloads keep their exact text")
func matterPayload() throws {
    let code = try #require(SetupCodeParser.parse("MT:abc123"))
    #expect(code.kind == .matter)
    #expect(code.value == "MT:ABC123")
    #expect(code.payload == "MT:ABC123")
}

@Test("Invalid codes are rejected", arguments: [
    "", "1234", "1234567", "123456789", "1234-56a8", "abcdefgh", "MT:", "MT:!!",
])
func rejects(_ raw: String) {
    #expect(SetupCodeParser.parse(raw) == nil)
}

@Test("The validation message matches the sheet")
func validationMessage() {
    #expect(SetupCodeParser.invalidMessage == "Enter an 8-digit HomeKit code or Matter code.")
}

@Test("Unknown categories fall back safely")
func categoryFallback() {
    #expect(AccessoryCategory.from("Light Bulb") == .lightBulb)
    #expect(AccessoryCategory.from("Something New") == .none)
}
