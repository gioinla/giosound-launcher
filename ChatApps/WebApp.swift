import AppKit
import WebKit

// Tiny Mac app that shows one chat website in its own window (remembers your login).
final class D: NSObject, NSApplicationDelegate, WKUIDelegate, NSWindowDelegate {
    var win: NSWindow!
    var web: WKWebView!
    func applicationDidFinishLaunching(_ n: Notification) {
        let info = Bundle.main.infoDictionary ?? [:]
        let url = URL(string: info["GioURL"] as? String ?? "https://chat.deepseek.com")!
        let name = info["CFBundleName"] as? String ?? "Chat"
        buildMenu(name)
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()
        web = WKWebView(frame: .zero, configuration: cfg)
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 820),
                       styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        win.title = name
        win.contentView = web
        win.setFrameAutosaveName("main")
        if !win.setFrameUsingName("main") { win.center() }
        win.delegate = self
        win.makeKeyAndOrderFront(nil)
        web.load(URLRequest(url: url))
        NSApp.activate(ignoringOtherApps: true)
    }
    // Links that want a new window open in the same window.
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        if let u = a.request.url { w.load(URLRequest(url: u)) }
        return nil
    }
    func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo, completionHandler done: @escaping ([URL]?) -> Void) {
        let o = NSOpenPanel(); o.allowsMultipleSelection = p.allowsMultipleSelection
        o.begin { done($0 == .OK ? o.urls : nil) }
    }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows v: Bool) -> Bool { win.makeKeyAndOrderFront(nil); return true }
    func windowShouldClose(_ s: NSWindow) -> Bool { win.orderOut(nil); return false }
    @objc func reload() { web.reload() }
    @objc func back() { web.goBack() }
    func buildMenu(_ name: String) {
        let main = NSMenu()
        func sub(_ t: String, _ items: [NSMenuItem]) { let m = NSMenu(title: t); items.forEach(m.addItem); let i = NSMenuItem(); i.submenu = m; main.addItem(i) }
        func it(_ t: String, _ s: Selector, _ k: String, _ target: AnyObject? = nil) -> NSMenuItem { let i = NSMenuItem(title: t, action: s, keyEquivalent: k); i.target = target; return i }
        sub(name, [it("Hide \(name)", #selector(NSApplication.hide(_:)), "h"), it("Quit \(name)", #selector(NSApplication.terminate(_:)), "q")])
        sub("Edit", [it("Undo", Selector(("undo:")), "z"), it("Redo", Selector(("redo:")), "Z"), .separator(),
                     it("Cut", #selector(NSText.cut(_:)), "x"), it("Copy", #selector(NSText.copy(_:)), "c"),
                     it("Paste", #selector(NSText.paste(_:)), "v"), it("Select All", #selector(NSText.selectAll(_:)), "a")])
        sub("View", [it("Reload", #selector(reload), "r", self), it("Back", #selector(back), "[", self)])
        sub("Window", [it("Close", #selector(NSWindow.performClose(_:)), "w"), it("Minimize", #selector(NSWindow.miniaturize(_:)), "m")])
        NSApp.mainMenu = main
    }
}
let d = D()
NSApplication.shared.delegate = d
NSApplication.shared.setActivationPolicy(.regular)
NSApplication.shared.run()
