import AppKit
import GomCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let clipboardSettings =
        "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Pasteboard"

    private let store: ClipboardStore
    private let keepAwake = KeepAwake()
    private lazy var statusMenu = StatusMenu(target: self)
    private lazy var powerMonitor = PowerMonitor { [unowned self] in refreshPower() }
    private lazy var clipboardMonitor = ClipboardMonitor(pasteboard: .general) { [unowned self] in save($0) }
    private lazy var searchPanel = SearchPanel(store: store)
    private lazy var searchHotKey = SearchHotKey { [unowned self] in searchClipboard() }
    private let updater = Updater()
    private lazy var power = powerMonitor.reading()
    private var countdownTimer: Timer?

    init(dataFolder: URL) {
        store = ClipboardStore(file: dataFolder.appending(path: "clipboard.sqlite", directoryHint: .notDirectory))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = shortcutMenu()
        refresh()
        powerMonitor.start()
        startTimer(every: 5, #selector(refreshPower)).tolerance = 0.5
        startTimer(every: 0.5, #selector(checkClipboard)).tolerance = 0.1
        searchHotKey.register()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(refreshPower), name: NSWorkspace.didWakeNotification, object: nil)
        Task { await deleteExpiredEachDay() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        keepAwake.stop()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        statusMenu.showClipboard(isPaused: clipboardMonitor.isPaused, isBlocked: clipboardMonitor.isBlocked)
        statusMenu.showStartAtLogin(isOn: SMAppService.mainApp.status == .enabled)
    }

    @objc func startAwake(_ item: NSMenuItem) {
        guard let duration = item.representedObject as? AwakeDuration else { return }
        do {
            try keepAwake.start(duration)
            Sound.awakeStarted?.restart()
        } catch {
            Self.log("Keep awake did not start", error)
            showAlert("Your Mac could not be kept awake", error)
        }
        countdownTimer?.invalidate()
        countdownTimer = nil
        if keepAwake.session?.isTimed == true {
            countdownTimer = startTimer(every: 1, #selector(refresh))
        }
        refresh()
    }

    @objc func stopAwake() {
        keepAwake.stop()
        refresh()
    }

    @objc func searchClipboard() {
        searchPanel.show()
    }

    @objc func togglePause() {
        clipboardMonitor.isPaused.toggle()
    }

    @objc func openClipboardSettings() {
        guard let url = URL(string: Self.clipboardSettings) else { return }
        NSWorkspace.shared.open(url)
    }

    @objc func checkForUpdates() {
        updater.start()
    }

    @objc func toggleStartAtLogin() {
        let loginItem = SMAppService.mainApp
        do {
            if loginItem.status == .enabled {
                try loginItem.unregister()
            } else {
                try loginItem.register()
            }
        } catch {
            Self.log("Start at login was not changed", error)
            showAlert("Start at login could not be changed", error)
        }
        if loginItem.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    @objc private func refresh() {
        if keepAwake.session?.hasEnded(at: .now) == true {
            keepAwake.stop()
            Sound.awakeEnded?.restart()
        }
        if keepAwake.session == nil {
            countdownTimer?.invalidate()
            countdownTimer = nil
        }
        statusMenu.show(keepAwake.session, power)
    }

    @objc private func refreshPower() {
        power = powerMonitor.reading()
        refresh()
    }

    @objc private func checkClipboard() {
        clipboardMonitor.check()
    }

    private func save(_ content: ClipboardContent) {
        let copyDate = Date.now
        Task {
            do {
                if try await store.add(content, at: copyDate) {
                    Sound.copied?.restart()
                }
            } catch {
                Self.log("Copied content was not saved", error)
            }
        }
    }

    private func deleteExpiredEachDay() async {
        await deleteExpired()
        // Unlike a timer, this also arrives when the Mac slept through midnight.
        for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
            await deleteExpired()
        }
    }

    private func deleteExpired() async {
        do {
            try await store.deleteExpired(at: .now)
        } catch {
            Self.log("Old entries were not deleted", error)
        }
    }

    @discardableResult
    private func startTimer(every interval: TimeInterval, _ selector: Selector) -> Timer {
        let timer = Timer(timeInterval: interval, target: self, selector: selector, userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    private func showAlert(_ message: String, _ error: any Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message
        alert.informativeText = error.localizedDescription
        NSApp.activate()
        alert.runModal()
    }

    private static func log(_ message: String, _ error: any Error) {
        let failure = error as NSError
        logger.error(
            "\(message, privacy: .public): \(failure.domain, privacy: .public) \(failure.code, privacy: .public)")
    }

    // A menu bar app shows no main menu, but without one Command-C, Command-V and Command-A do nothing in its
    // windows.
    private func shortcutMenu() -> NSMenu {
        let shortcuts = NSMenu()
        shortcuts.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        shortcuts.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        shortcuts.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        shortcuts.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let shortcutsItem = NSMenuItem()
        shortcutsItem.submenu = shortcuts
        let mainMenu = NSMenu()
        mainMenu.addItem(shortcutsItem)
        return mainMenu
    }
}
