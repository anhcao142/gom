import AppKit
import GomCore

@MainActor
final class StatusMenu {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let awakeHeader = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let stopItem = NSMenuItem(title: "Stop", action: #selector(AppDelegate.stopAwake), keyEquivalent: "")
    private let pauseItem = NSMenuItem(
        title: "Pause clipboard", action: #selector(AppDelegate.togglePause), keyEquivalent: "")
    private let accessItem = NSMenuItem(
        title: "Allow clipboard access…", action: #selector(AppDelegate.openClipboardSettings), keyEquivalent: "")
    private let loginItem = NSMenuItem(
        title: "Start at login", action: #selector(AppDelegate.toggleStartAtLogin), keyEquivalent: "")
    private var shownState: (isAwake: Bool, watts: [String])?

    init(target: AppDelegate) {
        let searchItem = NSMenuItem(
            title: "Search clipboard…", action: #selector(AppDelegate.searchClipboard),
            keyEquivalent: SearchShortcut.menuKey)
        searchItem.keyEquivalentModifierMask = SearchShortcut.menuModifiers
        let updateItem = NSMenuItem(
            title: "Check for Updates…", action: #selector(AppDelegate.checkForUpdates), keyEquivalent: "")
        for item in [stopItem, searchItem, pauseItem, accessItem, updateItem, loginItem] {
            item.target = target
        }
        awakeHeader.isEnabled = false

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = target
        menu.items = [
            awakeHeader,
            stopItem,
            Self.durationItem(.indefinite, target: target),
            Self.submenuItem("Minutes", groups: AwakeDuration.minuteGroups, target: target),
            Self.submenuItem("Hours", groups: [AwakeDuration.hourChoices], target: target),
            .separator(),
            searchItem,
            pauseItem,
            accessItem,
            .separator(),
            updateItem,
            loginItem,
            NSMenuItem(title: "Quit Gom", action: #selector(NSApplication.terminate), keyEquivalent: "q"),
        ]
        statusItem.menu = menu
    }

    func show(_ session: AwakeSession?, _ power: PowerReading) {
        let timeFormat = Date.FormatStyle(date: .omitted, time: .shortened)
        awakeHeader.title = session?.title(at: .now, timeFormat: timeFormat) ?? "Keep awake:"
        stopItem.isHidden = session == nil

        let state = (isAwake: session != nil, watts: power.lines)
        if let shownState, shownState == state { return }
        shownState = state
        statusItem.button?.image = StatusImage.image(isAwake: state.isAwake, watts: state.watts)
    }

    func showClipboard(isPaused: Bool, isBlocked: Bool) {
        pauseItem.state = isPaused ? .on : .off
        accessItem.isHidden = !isBlocked
    }

    func showStartAtLogin(isOn: Bool) {
        loginItem.state = isOn ? .on : .off
    }

    private static func submenuItem(
        _ title: String, groups: [[AwakeDuration]], target: AppDelegate
    ) -> NSMenuItem {
        let submenu = NSMenu()
        for group in groups {
            if !submenu.items.isEmpty {
                submenu.addItem(.separator())
            }
            for duration in group {
                submenu.addItem(durationItem(duration, target: target))
            }
        }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }

    private static func durationItem(_ duration: AwakeDuration, target: AppDelegate) -> NSMenuItem {
        let item = NSMenuItem(title: duration.title, action: #selector(AppDelegate.startAwake), keyEquivalent: "")
        item.representedObject = duration
        item.target = target
        return item
    }
}
