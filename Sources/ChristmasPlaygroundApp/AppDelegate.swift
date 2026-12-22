import AppKit

@MainActor
private final class DesktopSceneWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private var sceneWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private let audio = ParkAudio()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = icon
        }
        showScene()
        installStatusMenu()
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showScene()
        return true
    }

    private func showScene() {
        if let sceneWindow {
            sceneWindow.orderFrontRegardless()
            audio.setSceneVisible(!NSApp.isHidden)
            return
        }

        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let window = DesktopSceneWindow(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false,
            screen: screen
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.acceptsMouseMovedEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        window.contentView = ParkView(frame: NSRect(origin: .zero, size: screen.frame.size), audio: audio)
        window.orderFrontRegardless()
        sceneWindow = window
    }

    private func installStatusMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: "圣诞游乐场")

        let menu = NSMenu()
        menu.addItem(withTitle: "显示桌面场景", action: #selector(showSceneFromMenu), keyEquivalent: "").target = self
        menu.addItem(withTitle: "隐藏桌面场景", action: #selector(hideSceneFromMenu), keyEquivalent: "").target = self
        menu.addItem(.separator())
        let soundItem = NSMenuItem(title: "声音", action: nil, keyEquivalent: "")
        let soundMenu = NSMenu()
        soundMenu.addItem(withTitle: "静音", action: #selector(toggleMute), keyEquivalent: "").target = self
        soundMenu.addItem(.separator())
        for (title, value) in ParkAudio.volumeChoices {
            let level = soundMenu.addItem(withTitle: title, action: #selector(changeVolume), keyEquivalent: "")
            level.representedObject = NSNumber(value: value)
            level.target = self
        }
        let ambience = soundMenu.addItem(withTitle: "环境声", action: #selector(toggleAmbience), keyEquivalent: "")
        ambience.target = self
        if audio.loadError != nil {
            soundMenu.addItem(.separator())
            soundMenu.addItem(withTitle: "音频未能加载", action: nil, keyEquivalent: "")
        }
        soundItem.submenu = soundMenu
        menu.addItem(soundItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出圣诞游乐场", action: #selector(quit), keyEquivalent: "q").target = self
        item.menu = menu
        statusItem = item
    }

    @objc private func showSceneFromMenu() {
        showScene()
    }

    @objc private func hideSceneFromMenu() {
        sceneWindow?.orderOut(nil)
        audio.setSceneVisible(false)
    }

    @objc private func toggleMute() { audio.setMuted(!audio.muted) }

    @objc private func changeVolume(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? NSNumber else { return }
        audio.setVolume(value.floatValue)
        audio.setMuted(false)
    }

    @objc private func toggleAmbience() { audio.setAmbience(!audio.ambienceEnabled) }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(toggleMute) {
            menuItem.state = audio.muted ? .on : .off
        }
        if menuItem.action == #selector(changeVolume) {
            let value = (menuItem.representedObject as? NSNumber)?.floatValue ?? -1
            menuItem.state = abs(value - audio.volume) < 0.001 ? .on : .off
        }
        if menuItem.action == #selector(toggleAmbience) {
            menuItem.state = audio.ambienceEnabled ? .on : .off
        }
        return true
    }

    func applicationDidHide(_ notification: Notification) { audio.setSceneVisible(false) }
    func applicationDidUnhide(_ notification: Notification) { audio.setSceneVisible(sceneWindow?.isVisible == true) }
    func applicationWillTerminate(_ notification: Notification) {
        audio.shutdown()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @objc private func willSleep() { audio.setAwake(false) }
    @objc private func didWake() { audio.setAwake(true) }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
