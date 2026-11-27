import AppKit
import AVFoundation
import ServiceManagement
import SwiftUI

@main
struct PhoneDownMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular) // a real app: Dock icon + window, plus the menu bar icon
        app.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let watcher = Watcher()
    private let detector = Detector()
    private let nudger = Nudger()
    private let state = AppState()
    private var statusItem: NSStatusItem!
    private var window: NSWindow?
    private var screensAsleep = false

    private var pausedUntil: Date? {
        get { UserDefaults.standard.object(forKey: "pausedUntil") as? Date }
        set { UserDefaults.standard.set(newValue, forKey: "pausedUntil"); state.pausedUntil = newValue }
    }
    private var paused: Bool { (pausedUntil ?? .distantPast) > Date() }
    private var cameraAllowed: Bool { AVCaptureDevice.authorizationStatus(for: .video) == .authorized }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Brand.registerFonts()
        buildMainMenu()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        state.pickups = nudger.tally.pickups
        state.voiceOn = nudger.voiceOn
        state.pausedUntil = pausedUntil
        state.pause = { [weak self] seconds in self?.pause(until: Date().addingTimeInterval(seconds)) }
        state.pauseUntilTomorrow = { [weak self] in self?.pauseTomorrow() }
        state.resume = { [weak self] in self?.resume() }
        state.setVoice = { [weak self] on in self?.nudger.voiceOn = on; self?.state.voiceOn = on }
        state.allowCamera = { [weak self] in self?.askForCamera(explain: true) }
        nudger.onPickupEnded = { [weak self] in
            guard let self else { return }
            self.state.pickups = self.nudger.tally.pickups
        }

        watcher.onReading = { [weak self] r in DispatchQueue.main.async { self?.handle(r) } }

        let ws = NSWorkspace.shared.notificationCenter
        for (name, asleep) in [(NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false),
                               (NSWorkspace.sessionDidResignActiveNotification, true), (NSWorkspace.sessionDidBecomeActiveNotification, false)] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.screensAsleep = asleep
                self?.refreshCamera()
            }
        }
        // Resume on its own when a pause runs out; roll the pickups list over at midnight.
        Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.pausedUntil != nil && !self.paused { self.pausedUntil = nil; self.refreshCamera() }
            let today = self.nudger.tally.pickups
            if today != self.state.pickups { self.state.pickups = today; self.updateIcon() }
        }

        showWindow()
        askForCamera(explain: false)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    /// Closing the window keeps it watching. Quit from the menu to stop.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    // MARK: Window

    private func showWindow() {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 700),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = "Phone Down"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isMovableByWindowBackground = true
            w.backgroundColor = Brand.groundNS
            w.appearance = NSAppearance(named: .aqua)
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: MainView(state: state, session: watcher.session))
            w.setFrameAutosaveName("PhoneDownScanRoom")
            if !w.setFrameUsingName("PhoneDownScanRoom") { w.center() }
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func buildMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Hide Phone Down", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Phone Down", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        let windowItem = NSMenuItem()
        main.addItem(windowItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowItem.submenu = windowMenu
        NSApp.mainMenu = main
        NSApp.windowsMenu = windowMenu
    }

    // MARK: Camera

    private func askForCamera(explain: Bool) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            refreshCamera()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { _ in DispatchQueue.main.async { self.refreshCamera() } }
        default:
            refreshCamera()
            if explain, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func refreshCamera() {
        if cameraAllowed && !paused && !screensAsleep {
            watcher.start()
            if state.mode != .watching && state.mode != .onPhone { state.mode = .starting } // the first reading flips it to watching
        } else {
            watcher.stop()
            detector.reset()
            nudger.cancel()
            state.mode = !cameraAllowed ? (AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined ? .starting : .noCamera)
                : paused ? .paused : .asleep
        }
        updateIcon()
    }

    // MARK: Each reading

    private func handle(_ r: Reading) {
        guard !paused, !screensAsleep else { return }
        let v = detector.update(r)
        nudger.update(onPhone: v.onPhone, now: r.time)

        let mode: AppState.Mode = v.onPhone ? .onPhone : .watching
        if state.mode != mode { state.mode = mode; updateIcon() }
        state.reason = v.reason
        state.idle = r.idle
        state.cameraName = watcher.cameraName
        state.phoneSeconds = nudger.since.map { r.time.timeIntervalSince($0) } ?? 0
        state.nudged = nudger.chimed && v.onPhone
        if state.showCamera && window?.isVisible == true { state.live.update(r, v) }
        Log.reading(r, v)
    }

    // MARK: Menu bar

    private func updateIcon() {
        guard let button = statusItem?.button else { return }
        let symbol: String
        switch state.mode {
        case .noCamera: symbol = "exclamationmark.triangle"
        case .paused: symbol = "pause.circle"
        case .onPhone: symbol = "iphone.radiowaves.left.and.right"
        default: symbol = "iphone"
        }
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Phone Down")
        let n = state.pickups.count
        button.title = n > 0 ? " \(n)" : ""
        button.imagePosition = .imageLeading
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let n = state.pickups.count
        let header = NSMenuItem(title: n == 0 ? "No phone pickups today" : "Today: \(n) pickup\(n == 1 ? "" : "s") · \(clock(state.total))",
                                action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())
        menu.addItem(item("Open Phone Down", #selector(openWindow), key: "o"))
        switch state.mode {
        case .noCamera: menu.addItem(item("Allow the camera…", #selector(allowCamera)))
        case .paused: menu.addItem(item("Resume watching", #selector(resumeAction)))
        default:
            menu.addItem(item("Pause for 30 minutes", #selector(pause30)))
            menu.addItem(item("Pause for 1 hour", #selector(pause60)))
            menu.addItem(item("Pause until tomorrow", #selector(pauseTomorrowAction)))
        }
        menu.addItem(.separator())
        let login = item("Open at login", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(item("Open the logs folder", #selector(openLogs)))
        menu.addItem(.separator())
        menu.addItem(item("Quit Phone Down", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        return i
    }

    private func pause(until date: Date) { pausedUntil = date; refreshCamera() }
    private func pauseTomorrow() {
        let tomorrow = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400))
        pause(until: tomorrow.addingTimeInterval(6 * 3600)) // 6am tomorrow
    }
    private func resume() { pausedUntil = nil; refreshCamera() }

    @objc private func openWindow() { showWindow() }
    @objc private func pause30() { pause(until: Date().addingTimeInterval(30 * 60)) }
    @objc private func pause60() { pause(until: Date().addingTimeInterval(60 * 60)) }
    @objc private func pauseTomorrowAction() { pauseTomorrow() }
    @objc private func resumeAction() { resume() }
    @objc private func allowCamera() { askForCamera(explain: true) }
    @objc private func openLogs() { NSWorkspace.shared.open(Log.folder) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }
}
