import Foundation

/// Lightweight localization helper backed by `.lproj/Localizable.strings`.
/// Follows the iPhone/iPad system language (and iOS per-app Preferred Language in Settings).
public enum L10n {
    public static func tr(_ key: String) -> String {
        NSLocalizedString(key, tableName: nil, bundle: .main, value: key, comment: "")
    }

    public static func tr(_ key: String, _ args: CVarArg...) -> String {
        let format = NSLocalizedString(key, tableName: nil, bundle: .main, value: key, comment: "")
        return String(format: format, locale: Locale.current, arguments: args)
    }

    /// Loads a localized string from a specific `.lproj` bundle (used for verification tests).
    public static func tr(_ key: String, languageCode: String, table: String? = nil) -> String? {
        guard let path = Bundle.main.path(forResource: languageCode, ofType: "lproj"),
              let langBundle = Bundle(path: path) else {
            return nil
        }
        let sentinel = "__MISSING_L10N_KEY__"
        let result = langBundle.localizedString(forKey: key, value: sentinel, table: table)
        return result == sentinel ? nil : result
    }
}
