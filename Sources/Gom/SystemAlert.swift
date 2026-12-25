import CoreFoundation
import Foundation

// macOS shows this alert itself, in front of the active app, and it can wait on any thread. A menu bar app cannot
// count on coming to the front for an NSAlert once the user has moved on to another app.
enum SystemAlert {
    private static let responseMask: CFOptionFlags = 0b11

    static func show(_ title: String, _ message: String) {
        _ = ask(title, message, confirm: "OK", cancel: nil)
    }

    static func ask(_ title: String, _ message: String, confirm: String, cancel: String?) -> Bool {
        let icon = Bundle.main.url(forResource: "Gom", withExtension: "icns")
        var response: CFOptionFlags = 0
        let status = CFUserNotificationDisplayAlert(
            0, kCFUserNotificationPlainAlertLevel, icon as CFURL?, nil, nil, title as CFString, message as CFString,
            confirm as CFString, cancel as CFString?, nil, &response)
        guard status == 0 else {
            logger.error("Alert was not shown: \(status, privacy: .public)")
            return false
        }
        return response & responseMask == kCFUserNotificationDefaultResponse
    }
}
