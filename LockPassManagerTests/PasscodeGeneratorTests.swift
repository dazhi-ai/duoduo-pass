import XCTest
@testable import LockPassManager

final class PasscodeGeneratorTests: XCTestCase {
    private let generator = PasscodeGenerator()

    func testGeneratesSixDigitPasscodeAvoidingWeakPatternsAndHistory() throws {
        let policy = PasscodePolicy(format: .sixDigitNumeric)
        let recent = ["849207", "391746", "604825"]

        for _ in 0..<50 {
            let code = try generator.generate(policy: policy, recentPasscodes: recent)
            XCTAssertEqual(code.count, 6)
            XCTAssertTrue(code.allSatisfy(\.isNumber))
            XCTAssertFalse(recent.contains(code))
            XCTAssertTrue(generator.isAcceptable(code, policy: policy, excluded: Set(recent)))
        }
    }

    func testRejectsWeakSixDigitPatterns() {
        let policy = PasscodePolicy(format: .sixDigitNumeric)
        XCTAssertFalse(generator.isAcceptable("123456", policy: policy, excluded: []))
        XCTAssertFalse(generator.isAcceptable("654321", policy: policy, excluded: []))
        XCTAssertFalse(generator.isAcceptable("111111", policy: policy, excluded: []))
        XCTAssertFalse(generator.isAcceptable("121212", policy: policy, excluded: []))
        XCTAssertFalse(generator.isAcceptable("482482", policy: policy, excluded: []))
        XCTAssertFalse(generator.isAcceptable("202609", policy: policy, excluded: []))
        XCTAssertFalse(generator.isAcceptable("149941", policy: policy, excluded: []))
        XCTAssertTrue(generator.isAcceptable("849207", policy: policy, excluded: []))
    }

    func testGeneratesAlphanumericWithLettersAndDigits() throws {
        let policy = PasscodePolicy(format: .alphanumeric, customLength: 8)
        for _ in 0..<20 {
            let code = try generator.generate(policy: policy)
            XCTAssertEqual(code.count, 8)
            XCTAssertNotNil(code.rangeOfCharacter(from: .letters))
            XCTAssertNotNil(code.rangeOfCharacter(from: .decimalDigits))
        }
    }

    func testGroupedDisplayFormatting() {
        XCTAssertEqual(PasscodeDisplayFormatter.grouped("849207"), "849 207")
        XCTAssertEqual(PasscodeDisplayFormatter.grouped("4829"), "48 29")
        XCTAssertEqual(PasscodeDisplayFormatter.grouped("83920147"), "8392 0147")
    }

    func testGeneratesStrongAccountPasswordsWithAndWithoutSymbols() {
        let symbolSet = CharacterSet(charactersIn: "!@#$%^&*?-_")

        for length in [8, 12, 16] {
            let withSymbols = generator.generateAccountPassword(length: length, includeSymbols: true)
            XCTAssertEqual(withSymbols.count, length)
            XCTAssertNotNil(withSymbols.rangeOfCharacter(from: .uppercaseLetters))
            XCTAssertNotNil(withSymbols.rangeOfCharacter(from: .lowercaseLetters))
            XCTAssertNotNil(withSymbols.rangeOfCharacter(from: .decimalDigits))
            XCTAssertNotNil(withSymbols.rangeOfCharacter(from: symbolSet))

            let withoutSymbols = generator.generateAccountPassword(length: length, includeSymbols: false)
            XCTAssertEqual(withoutSymbols.count, length)
            XCTAssertNil(withoutSymbols.rangeOfCharacter(from: symbolSet))
        }
    }
}
