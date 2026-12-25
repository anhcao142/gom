import AppKit
import Carbon.HIToolbox

enum SearchShortcut {
    static let menuKey = "v"
    static let menuModifiers: NSEvent.ModifierFlags = [.control, .option]
    static let keyCode = UInt32(kVK_ANSI_V)
    static let carbonModifiers = UInt32(controlKey | optionKey)
}

@MainActor
final class SearchHotKey {
    private static let signature: OSType = 0x476F_6D20

    private let onPress: () -> Void

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
    }

    func register() {
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let context = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, context in
                guard let context else { return OSStatus(eventNotHandledErr) }
                let hotKey = Unmanaged<SearchHotKey>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated { hotKey.onPress() }
                return noErr
            }, 1, &pressed, context, nil)
        guard handlerStatus == noErr else {
            logger.error("Search shortcut has no handler: \(handlerStatus, privacy: .public)")
            return
        }

        var hotKey: EventHotKeyRef?
        let status = RegisterEventHotKey(
            SearchShortcut.keyCode, SearchShortcut.carbonModifiers, EventHotKeyID(signature: Self.signature, id: 1),
            GetApplicationEventTarget(), 0, &hotKey)
        if status != noErr {
            logger.error("Search shortcut was not registered: \(status, privacy: .public)")
        }
    }
}
