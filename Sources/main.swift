import AppKit
import SwiftUI
import Carbon.HIToolbox
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static var shared: AppDelegate!
    let store = Store()
    var panel: LauncherPanel!
    var badge: NSPanel!
    var statusItem: NSStatusItem!
    var player: PlayerWindowController?
    var lastToggle = Date.distantPast
    var escMonitor: Any?
    var outsideClickMonitor: Any?
    var hotKeys: [EventHotKeyRef?] = []

    var playerIsKey: Bool { player?.window.isKeyWindow == true }

    func applicationDidFinishLaunching(_ n: Notification) {
        _ = GlobalKeys.shared
        _ = Player.shared
        store.rescan()
        buildPanel()
        buildBadge()
        buildStatusItem()
        registerHotKeys()
        let pads = gl_start_multitouch(pinchCallback)
        NSLog("Giosound Launcher: trackpads watched = \(pads)")
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            if e.keyCode == 53, let p = self?.panel, p.isVisible, e.window === p { self?.hideLauncher(); return nil }
            return e
        }
        // Click anywhere outside the launcher (another app, the desktop, the synth player) -> launcher goes away.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            DispatchQueue.main.async { if self?.panel.isVisible == true { self?.hideLauncher() } }
        }
        _ = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] e in
            if let p = self?.panel, p.isVisible, e.window !== p { self?.hideLauncher() }
            return e
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            let other = (n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier != getpid()
            if other, self?.panel.isVisible == true { self?.hideLauncher() }
        }
        firstRunSetup()
        startAppleGridWatch()
        if CommandLine.arguments.contains("--show") { showLauncher() }
        if CommandLine.arguments.contains("--gridtest") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                print("TEST start apple=\(appleAppsVisible()) ours=\(self.panel.isVisible)")
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Apps.app"), configuration: NSWorkspace.OpenConfiguration())
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    print("TEST after Apple grid opened: apple=\(appleAppsVisible()) ours=\(self.panel.isVisible)")
                    // Now simulate a pinch that opens ours AND Apple's at once.
                    self.hideLauncher(); self.lastToggle = .distantPast
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                        self.lastToggle = .distantPast
                        pinchCallback()
                        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Apps.app"), configuration: NSWorkspace.OpenConfiguration())
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            print("TEST after pinch: apple=\(appleAppsVisible()) ours=\(self.panel.isVisible)")
                            fflush(stdout); NSApp.terminate(nil)
                        }
                    }
                }
            }
        }
        if CommandLine.arguments.contains("--pinchtest") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                print("TEST apple before=\(appleAppsVisible())")
                self.lastToggle = .distantPast
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Apps.app"), configuration: NSWorkspace.OpenConfiguration())
                pinchCallback()
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    print("TEST apple after=\(appleAppsVisible()) launcher=\(self.panel.isVisible) key=\(self.panel.isKeyWindow)")
                    fflush(stdout); NSApp.terminate(nil)
                }
            }
        }
        if CommandLine.arguments.contains("--selftest") {
            lastToggle = .distantPast; showLauncher()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                print("TEST launcher before=\(self.panel.isVisible)")
                if let a = self.store.apps.first(where: { $0.auKey != nil }) { self.store.open(a) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                    print("TEST launcher after=\(self.panel.isVisible) player=\(self.player?.window.isVisible == true) playerKey=\(self.player?.window.isKeyWindow == true)")
                    fflush(stdout); NSApp.terminate(nil)
                }
            }
        }
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--snap"), i + 1 < args.count {
            let out = args[i + 1]
            let synthName = args.firstIndex(of: "--synth").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
            if let synthName {
                let key = Player.shared.instruments.first { $0.name == synthName }.map(componentKey)
                showPlayer(select: key)
            } else {
                lastToggle = .distantPast; showLauncher()
                if let g = args.firstIndex(of: "--group"), g + 1 < args.count { store.selected = args[g + 1] }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                let v: NSView? = synthName != nil ? self.player?.window.contentView : self.panel.contentView
                if let v, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                    v.cacheDisplay(in: v.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: out))
                }
                let p = Player.shared
                let blanks = self.store.apps.filter { $0.path != nil && !bundleHasRealIcon($0.path!) }
                print("BLANKS \(blanks.count): " + Dictionary(grouping: blanks, by: { $0.group }).map { "\($0.key)=\($0.value.count)" }.joined(separator: " "))
                print("SNAP status=\(p.status) presets=\(p.presets.count) synths=\(p.instruments.count) apps=\(self.store.apps.count)")
                fflush(stdout)
                NSApp.terminate(nil)
            }
        }
    }

    // Downloaded copies: start at login by themselves, and show the launcher once so people see it works.
    func firstRunSetup() {
        let agent = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/com.giosound.launcher.plist")
        if !FileManager.default.fileExists(atPath: agent.path), SMAppService.mainApp.status != .enabled {
            try? SMAppService.mainApp.register()
        }
        if !UserDefaults.standard.bool(forKey: "welcomed") {
            UserDefaults.standard.set(true, forKey: "welcomed")
            if !CommandLine.arguments.contains("--snap") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.lastToggle = .distantPast; self.showLauncher() }
            }
        }
    }

    // MARK: Launcher panel

    func buildPanel() {
        panel = LauncherPanel(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 800),
                              styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.delegate = self
        panel.appearance = NSAppearance(named: .darkAqua)
        let fx = NSVisualEffectView()
        fx.material = .hudWindow
        fx.blendingMode = .behindWindow
        fx.state = .active
        fx.wantsLayer = true
        fx.layer?.cornerRadius = 30
        fx.layer?.masksToBounds = true
        let host = NSHostingView(rootView: LauncherView(store: store))
        host.translatesAutoresizingMaskIntoConstraints = false
        fx.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: fx.leadingAnchor), host.trailingAnchor.constraint(equalTo: fx.trailingAnchor),
            host.topAnchor.constraint(equalTo: fx.topAnchor), host.bottomAnchor.constraint(equalTo: fx.bottomAnchor),
        ])
        panel.contentView = fx
    }

    func toggleLauncher() {
        guard Date().timeIntervalSince(lastToggle) > 0.8 else { return }
        lastToggle = Date()
        if panel.isVisible { hideLauncher() } else { showLauncher() }
    }

    func showLauncher() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main!
        let vis = screen.visibleFrame
        let size = NSSize(width: min(1320, vis.width * 0.9), height: min(880, vis.height * 0.88))
        panel.setFrame(NSRect(x: vis.midX - size.width / 2, y: vis.midY - size.height / 2, width: size.width, height: size.height), display: true)
        store.query = ""
        store.rescan()
        GlobalKeys.shared.paused = true
        updateBadge()
        panel.makeKeyAndOrderFront(nil)
        store.focusTick += 1
        lastShown = Date()
    }

    func hideLauncher() {
        panel.orderOut(nil)
        lastToggle = Date()   // a pinch that is still ending can't pop it straight back up
        GlobalKeys.shared.paused = false
        updateBadge()
    }

    func windowDidResignKey(_ n: Notification) {
        if (n.object as? NSWindow) === panel { hideLauncher() }
    }

    var lastShown = Date.distantPast
    var appleGridWasUp = false

    // Whenever Apple's own Apps grid shows up (pinch, Dock icon, F4 key…) swap it for ours.
    func startAppleGridWatch() {
        Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self else { return }
            let up = appleAppsVisible()
            if up && !self.appleGridWasUp {
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Apps.app"), configuration: NSWorkspace.OpenConfiguration())
                // If you just pinched ours closed, only close Apple's — don't pop ours back up.
                let justClosed = !self.panel.isVisible && Date().timeIntervalSince(self.lastToggle) < 1.5 && Date().timeIntervalSince(self.lastShown) > 1.5
                if !self.panel.isVisible && !justClosed { self.lastToggle = .distantPast; self.showLauncher() }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { if self.panel.isVisible { self.panel.makeKeyAndOrderFront(nil) } }
            }
            self.appleGridWasUp = up
        }
    }

    // Close Apple's grid if the pinch opened it, and keep ours in front.
    func shutAppleApps(tries: Int) {
        guard tries > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            if appleAppsVisible() {
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Apps.app"), configuration: NSWorkspace.OpenConfiguration())
                if Date().timeIntervalSince(self.lastShown) < 2, !self.panel.isVisible { self.reshowLauncher() }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { if Date().timeIntervalSince(self.lastShown) < 2.5, self.panel.isVisible { self.panel.makeKeyAndOrderFront(nil) } }
            } else { self.shutAppleApps(tries: tries - 1) }
        }
    }
    func reshowLauncher() {
        GlobalKeys.shared.paused = true
        panel.makeKeyAndOrderFront(nil)
        store.focusTick += 1
    }

    // MARK: Synth Player

    func showPlayer(select key: String?) {
        if player == nil { player = PlayerWindowController() }
        player?.show(select: key)
    }

    // MARK: "Keys ON" badge

    func buildBadge() {
        badge = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 600, height: 70), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        badge.level = .statusBar
        badge.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        badge.isOpaque = false
        badge.backgroundColor = .clear
        badge.ignoresMouseEvents = true
        badge.hasShadow = true
        badge.contentView = NSHostingView(rootView: BadgeView())
    }

    func updateBadge() {
        let g = GlobalKeys.shared
        let show = (g.on && !g.paused) || g.waitingForPermission
        statusItem?.button?.image = NSImage(systemSymbolName: g.on ? "pianokeys.inverse" : "square.grid.3x3.fill", accessibilityDescription: "Giosound Launcher")
        guard show else { badge.orderOut(nil); return }
        DispatchQueue.main.async {
            let fit = self.badge.contentView?.fittingSize ?? NSSize(width: 600, height: 70)
            let vis = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
            self.badge.setFrame(NSRect(x: vis.midX - fit.width / 2, y: vis.minY + 24, width: fit.width, height: fit.height), display: true)
            self.badge.orderFrontRegardless()
        }
    }

    // MARK: Menu bar icon

    func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "square.grid.3x3.fill", accessibilityDescription: "Giosound Launcher")
        let m = NSMenu()
        m.addItem(item("Open Launcher        ⌃⌥L", #selector(menuLauncher)))
        m.addItem(item("Play Synths             ⌃⌥P", #selector(menuPlayer)))
        m.addItem(item("Play Keys on / off    ⌃⌥K", #selector(menuKeys)))
        m.addItem(.separator())
        m.addItem(item("Quit Giosound Launcher", #selector(menuQuit)))
        statusItem.menu = m
    }
    func item(_ t: String, _ s: Selector) -> NSMenuItem { let i = NSMenuItem(title: t, action: s, keyEquivalent: ""); i.target = self; return i }
    @objc func menuLauncher() { lastToggle = .distantPast; showLauncher() }
    @objc func menuPlayer() { showPlayer(select: nil) }
    @objc func menuKeys() { GlobalKeys.shared.toggle() }
    @objc func menuQuit() { NSApp.terminate(nil) }

    // MARK: Hotkeys: Control+Option+L = launcher, Control+Option+P = synth player

    func registerHotKeys() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &hk)
            DispatchQueue.main.async {
                if hk.id == 1 { AppDelegate.shared.toggleLauncher() } else { AppDelegate.shared.showPlayer(select: nil) }
            }
            return noErr
        }, 1, &spec, nil, nil)
        for (id, key) in [(UInt32(1), kVK_ANSI_L), (UInt32(2), kVK_ANSI_P)] {
            var ref: EventHotKeyRef?
            RegisterEventHotKey(UInt32(key), UInt32(controlKey | optionKey), EventHotKeyID(signature: OSType(0x47494F4C), id: id),
                                GetApplicationEventTarget(), 0, &ref)
            hotKeys.append(ref)
        }
    }
}

// Trackpad pinch (4 or 5 fingers squeezing in) -> open / close the launcher.
let pinchCallback: @convention(c) () -> Void = {
    DispatchQueue.main.async {
        let d = AppDelegate.shared!
        d.toggleLauncher()   // Apple's grid, if the pinch also opened it, is closed by startAppleGridWatch().
    }
}

// Apple's own "Apps" grid (drawn by the Siri / Spotlight process in new macOS) also opens on the pinch.
func appleAppsVisible() -> Bool {
    guard let l = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return false }
    return l.contains { w in
        let owner = w[kCGWindowOwnerName as String] as? String ?? ""
        let layer = w[kCGWindowLayer as String] as? Int ?? 0
        let width = (w[kCGWindowBounds as String] as? [String: Any])?["Width"] as? Double ?? 0
        return ["Siri", "Spotlight", "Apps"].contains(owner) && layer > 0 && width >= 600
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
AppDelegate.shared = delegate
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
