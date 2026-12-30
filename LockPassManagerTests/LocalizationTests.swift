import XCTest
@testable import LockPassManager

final class LocalizationTests: XCTestCase {
    private let supportedLanguages = ["zh-Hans", "en", "fr", "ko", "ja"]

    func testAllFiveLanguagesHaveDisplayNameAndFaceIDUsageInInfoPlistStrings() throws {
        for lang in supportedLanguages {
            let displayName = L10n.tr("CFBundleDisplayName", languageCode: lang, table: "InfoPlist")
            let faceIDReason = L10n.tr("NSFaceIDUsageDescription", languageCode: lang, table: "InfoPlist")

            XCTAssertNotNil(displayName, "Missing CFBundleDisplayName for \(lang)")
            XCTAssertNotNil(faceIDReason, "Missing NSFaceIDUsageDescription for \(lang)")

            if lang == "zh-Hans" {
                XCTAssertEqual(displayName, "多多密码管理器")
            } else {
                XCTAssertEqual(displayName, "DuoDuo Pass", "Overseas app name should be DuoDuo Pass for \(lang)")
            }
        }
    }

    func testAllFiveLanguagesLoadCoreLocalizableStrings() throws {
        let sampleKeys = [
            "app.name",
            "tab.lockscreen",
            "tab.accounts",
            "tab.settings",
            "settings.security.title",
            "mail.default_subject_prefix",
            "mail.missing_btn.icloud",
            "mail.missing_btn.recipient",
            "proof.hero.title",
            "icloud.diagram.step1.title"
        ]

        for lang in supportedLanguages {
            for key in sampleKeys {
                let value = L10n.tr(key, languageCode: lang)
                XCTAssertNotNil(value, "Missing key '\(key)' in \(lang).lproj/Localizable.strings")
                XCTAssertFalse(value?.isEmpty ?? true, "Empty value for '\(key)' in \(lang)")
            }
        }

        // Verify distinct localized values across languages
        XCTAssertEqual(L10n.tr("tab.settings", languageCode: "zh-Hans"), "设置")
        XCTAssertEqual(L10n.tr("tab.settings", languageCode: "en"), "Settings")
        XCTAssertEqual(L10n.tr("tab.settings", languageCode: "fr"), "Réglages")
        XCTAssertEqual(L10n.tr("tab.settings", languageCode: "ko"), "설정")
        XCTAssertEqual(L10n.tr("tab.settings", languageCode: "ja"), "設定")
    }
}
