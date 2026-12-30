import Foundation
#if canImport(UIKit)
import UIKit
import UniformTypeIdentifiers
#endif

public enum ClipboardService {
    /// Copies sensitive text with `.localOnly: true` (prevents Apple Universal Clipboard
    /// from syncing the passcode to another nearby iPad/iPhone signed into the same Apple ID!)
    /// and automatic expiration after `expirationSeconds`.
    @MainActor
    public static func copySensitive(_ text: String, expirationSeconds: Int = 90) {
        #if canImport(UIKit)
        let clamped = max(15, min(expirationSeconds, 600))
        let item: [String: Any] = [UTType.plainText.identifier: text]
        let options: [UIPasteboard.OptionsKey: Any] = [
            .localOnly: true,
            .expirationDate: Date().addingTimeInterval(TimeInterval(clamped))
        ]
        UIPasteboard.general.setItems([item], options: options)
        #endif
    }
}
