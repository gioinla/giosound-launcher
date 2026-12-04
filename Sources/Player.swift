import AppKit
import SwiftUI
import AVFoundation
import AudioToolbox
import CoreAudioKit
import CoreMIDI

func componentKey(_ c: AVAudioUnitComponent) -> String {
    let d = c.audioComponentDescription
    return String(format: "%08x-%08x-%08x", d.componentType, d.componentSubType, d.componentManufacturer)
}

/// Hosts one soft synth (Audio Unit) at a time, with its own screen, and plays it from the
/// laptop keys and from every MIDI keyboard that's plugged in.
final class Player: NSObject, ObservableObject {
    static let shared = Player()

    @Published var instruments: [AVAudioUnitComponent] = []
    @Published var currentKey: String?
    @Published var loading = false
    @Published var status = "Pick a synth on the left."
    @Published var presets: [AUAudioUnitPreset] = []
    @Published var presetIndex = -1
    @Published var savedSounds: [String] = []
    @Published var favorites: Set<String> = []
    @Published var query = ""
    @Published var volume: Float = 0.8 { didSet { engine.mainMixerNode.outputVolume = volume } }
    @Published var midiInputs: [String] = []

    let engine = AVAudioEngine()
    var unit: AVAudioUnit?
    var midiBlock: AUScheduleMIDIEventBlock?
    var loadToken = 0
    var hostView: ((NSView?) -> Void)?
    var midiClient = MIDIClientRef()
    var midiIn = MIDIPortRef()

    let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/GioLauncher/sounds")

    override init() {
        super.init()
        favorites = Set(UserDefaults.standard.stringArray(forKey: "favSynths") ?? [])
        reloadList()
        setupMIDI()
    }

    func reloadList() {
        let d = AudioComponentDescription(componentType: kAudioUnitType_MusicDevice, componentSubType: 0,
                                          componentManufacturer: 0, componentFlags: 0, componentFlagsMask: 0)
        instruments = AVAudioUnitComponentManager.shared().components(matching: d)
            .sorted {
                // Famous machines sit together (all the 303s, all the Junos…), everything else A–Z.
                let a = knownFamily($0.name) ?? $0.name, b = knownFamily($1.name) ?? $1.name
                if a != b { return a.localizedStandardCompare(b) == .orderedAscending }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
    }

    var current: AVAudioUnitComponent? { instruments.first { componentKey($0) == currentKey } }

    func component(_ key: String) -> AVAudioUnitComponent? { instruments.first { componentKey($0) == key } }

    var filtered: [AVAudioUnitComponent] {
        let q = query.trimmingCharacters(in: .whitespaces)
        let list: [AVAudioUnitComponent]
        if q.isEmpty {
            list = instruments.filter { favorites.contains(componentKey($0)) } + instruments.filter { !favorites.contains(componentKey($0)) }
        } else {
            list = instruments.compactMap { c -> (AVAudioUnitComponent, Int)? in
                let s = max(searchScore(query: q, name: c.name) ?? -1, (searchScore(query: q, name: c.manufacturerName) ?? -1) - 200)
                return s >= 0 ? (c, s) : nil
            }.sorted { $0.1 > $1.1 }.map { $0.0 }
        }
        return list
    }

    func toggleFavorite(_ key: String) {
        if favorites.contains(key) { favorites.remove(key) } else { favorites.insert(key) }
        UserDefaults.standard.set(Array(favorites), forKey: "favSynths")
    }

    // MARK: Loading a synth

    func select(key: String) {
        guard let c = component(key) else { return }
        if key == currentKey && unit != nil { return }
        saveSound(named: "_last")
        teardown()
        currentKey = key
        UserDefaults.standard.set(key, forKey: "lastSynth")
        loading = true
        status = "Loading \(c.name)…"
        loadToken += 1
        let token = loadToken
        let desc = c.audioComponentDescription
        AVAudioUnit.instantiate(with: desc, options: []) { au, _ in
            if let au {
                DispatchQueue.main.async { self.install(au, token: token) }
            } else {
                // Older Intel-only synths have to run in a separate process.
                AVAudioUnit.instantiate(with: desc, options: .loadOutOfProcess) { au2, err in
                    DispatchQueue.main.async {
                        if let au2 { self.install(au2, token: token) }
                        else if token == self.loadToken {
                            self.loading = false
                            self.status = "Couldn't open \(c.name). \(err?.localizedDescription ?? "")"
                        }
                    }
                }
            }
        }
    }

    private func install(_ au: AVAudioUnit, token: Int) {
        guard token == loadToken else { return }
        engine.attach(au)
        let outFmt = engine.outputNode.outputFormat(forBus: 0)
        let sr = outFmt.sampleRate > 0 ? outFmt.sampleRate : 48000
        let fmt = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2)
        engine.connect(au, to: engine.mainMixerNode, format: fmt)
        unit = au
        loadSound(named: "_last", quiet: true)
        engine.mainMixerNode.outputVolume = volume
        setSmallBuffer()
        do { try engine.start() } catch { status = "Audio didn't start: \(error.localizedDescription)" }
        midiBlock = au.auAudioUnit.scheduleMIDIEventBlock
        presets = au.auAudioUnit.factoryPresets ?? []
        presetIndex = -1
        refreshSaved()
        loading = false
        status = midiInputs.isEmpty ? "Play with your laptop keys." : "Play with your laptop keys or: \(midiInputs.joined(separator: ", "))"
        requestUI(au)
    }

    private func setSmallBuffer() {
        guard let ou = engine.outputNode.audioUnit else { return }
        var frames: UInt32 = 256
        AudioUnitSetProperty(ou, kAudioDevicePropertyBufferFrameSize, kAudioUnitScope_Global, 0, &frames, UInt32(MemoryLayout<UInt32>.size))
    }

    func teardown() {
        KeyPlayer.shared.allOff(send: send)
        hostView?(nil)
        if let u = unit {
            engine.stop()
            engine.disconnectNodeOutput(u)
            engine.detach(u)
        }
        unit = nil
        midiBlock = nil
        presets = []
    }

    func close() {
        saveSound(named: "_last")
        teardown()
        currentKey = nil
        status = "Pick a synth on the left."
    }

    // MARK: The synth's own screen

    private func requestUI(_ au: AVAudioUnit) {
        au.auAudioUnit.requestViewController { vc in
            DispatchQueue.main.async {
                guard self.unit === au else { return }
                if let v = vc?.view { self.hostView?(v); return }
                if let v = self.cocoaView(au.audioUnit) { self.hostView?(v); return }
                let g = AUGenericView(audioUnit: au.audioUnit)
                g.showsExpertParameters = true
                g.frame = NSRect(x: 0, y: 0, width: 700, height: 420)
                self.hostView?(g)
            }
        }
    }

    private func cocoaView(_ au: AudioUnit) -> NSView? {
        var size: UInt32 = 0
        var writable: DarwinBoolean = false
        guard AudioUnitGetPropertyInfo(au, kAudioUnitProperty_CocoaUI, kAudioUnitScope_Global, 0, &size, &writable) == noErr, size > 0 else { return nil }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: 16)
        defer { raw.deallocate() }
        guard AudioUnitGetProperty(au, kAudioUnitProperty_CocoaUI, kAudioUnitScope_Global, 0, raw, &size) == noErr else { return nil }
        let info = raw.assumingMemoryBound(to: AudioUnitCocoaViewInfo.self).pointee
        let url = info.mCocoaAUViewBundleLocation.takeUnretainedValue() as URL
        let className = info.mCocoaAUViewClass.takeUnretainedValue() as String
        guard let bundle = Bundle(url: url), bundle.load(),
              let cls = bundle.classNamed(className) as? NSObject.Type else { return nil }
        let factory = cls.init()
        let sel = NSSelectorFromString("uiViewForAudioUnit:withSize:")
        guard factory.responds(to: sel) else { return nil }
        typealias Make = @convention(c) (AnyObject, Selector, AudioUnit, NSSize) -> Unmanaged<NSView>?
        let make = unsafeBitCast(factory.method(for: sel), to: Make.self)
        return make(factory, sel, au, NSSize(width: 800, height: 500))?.takeUnretainedValue()
    }

    // MARK: Notes

    func send(_ b: [UInt8]) {
        guard let blk = midiBlock, !b.isEmpty else { return }
        b.withUnsafeBufferPointer { blk(AUEventSampleTimeImmediate, 0, b.count, $0.baseAddress!) }
    }

    private func setupMIDI() {
        MIDIClientCreateWithBlock("Gio Synth Player" as CFString, &midiClient) { note in
            if note.pointee.messageID == .msgSetupChanged { DispatchQueue.main.async { Player.shared.connectSources() } }
        }
        MIDIInputPortCreateWithBlock(midiClient, "In" as CFString, &midiIn) { list, _ in
            for packet in list.unsafeSequence() {
                let len = Int(packet.pointee.length)
                let bytes: [UInt8] = withUnsafeBytes(of: packet.pointee.data) { Array($0.prefix(len)) }
                guard let first = bytes.first, first < 0xF8 else { continue }   // skip clock / active sensing
                Player.shared.send(bytes)
            }
        }
        connectSources()
    }

    func connectSources() {
        var names: [String] = []
        for i in 0..<MIDIGetNumberOfSources() {
            let s = MIDIGetSource(i)
            MIDIPortDisconnectSource(midiIn, s)
            if s == GlobalKeys.shared.src { continue }   // don't double up with our own Play Keys
            MIDIPortConnectSource(midiIn, s, nil)
            var cf: Unmanaged<CFString>?
            if MIDIObjectGetStringProperty(s, kMIDIPropertyDisplayName, &cf) == noErr, let n = cf?.takeRetainedValue() { names.append(n as String) }
        }
        midiInputs = names
    }

    // MARK: Patches

    func choosePreset(_ i: Int) {
        guard let au = unit, presets.indices.contains(i) else { return }
        au.auAudioUnit.currentPreset = presets[i]
        presetIndex = i
        status = "Patch: \(presets[i].name)"
    }

    func stepPreset(_ d: Int) {
        guard !presets.isEmpty else { status = "This synth keeps its patches inside its own screen."; return }
        let i = presetIndex < 0 ? (d > 0 ? 0 : presets.count - 1) : (presetIndex + d + presets.count) % presets.count
        choosePreset(i)
    }

    func stepSynth(_ d: Int) {
        let list = filtered
        guard !list.isEmpty else { return }
        let i = list.firstIndex { componentKey($0) == currentKey } ?? -1
        let n = i < 0 ? 0 : max(0, min(list.count - 1, i + d))
        select(key: componentKey(list[n]))
    }

    private var soundDir: URL? { currentKey.map { dir.appendingPathComponent($0) } }

    func refreshSaved() {
        guard let d = soundDir, let items = try? FileManager.default.contentsOfDirectory(atPath: d.path) else { savedSounds = []; return }
        savedSounds = items.filter { $0.hasSuffix(".plist") && !$0.hasPrefix("_") }.map { String($0.dropLast(6)) }.sorted()
    }

    func saveSound(named name: String) {
        guard let au = unit, let d = soundDir, let state = au.auAudioUnit.fullState else { return }
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        if let data = try? PropertyListSerialization.data(fromPropertyList: state, format: .binary, options: 0) {
            try? data.write(to: d.appendingPathComponent(name + ".plist"))
        }
        if !name.hasPrefix("_") { refreshSaved(); status = "Saved \"\(name)\"" }
    }

    func loadSound(named name: String, quiet: Bool = false) {
        guard let au = unit, let d = soundDir,
              let data = try? Data(contentsOf: d.appendingPathComponent(name + ".plist")),
              let state = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return }
        au.auAudioUnit.fullState = state
        if !quiet { status = "Loaded \"\(name)\"" }
    }

    func askAndSave() {
        let a = NSAlert()
        a.messageText = "Name this sound"
        a.informativeText = "It's saved with this synth, so you can come back to it."
        let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 28))
        f.font = .systemFont(ofSize: 16)
        a.accessoryView = f
        a.addButton(withTitle: "Save")
        a.addButton(withTitle: "Cancel")
        a.window.initialFirstResponder = f
        if a.runModal() == .alertFirstButtonReturn {
            let n = f.stringValue.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/", with: "-")
            if !n.isEmpty { saveSound(named: n) }
        }
    }
}

// MARK: - Player window

final class PlayerWindowController: NSObject, NSWindowDelegate {
    let window: NSWindow
    let scroll = NSScrollView()
    var keyMonitor: Any?

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 820),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        super.init()
        window.title = "Synth Player"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.backgroundColor = NSColor(white: 0.09, alpha: 1)
        window.appearance = NSAppearance(named: .darkAqua)
        window.minSize = NSSize(width: 900, height: 560)

        let root = NSView()
        let list = NSHostingView(rootView: SynthListView(player: Player.shared))
        let top = NSHostingView(rootView: TopBarView(player: Player.shared, keys: KeyPlayer.shared))
        let piano = NSHostingView(rootView: PianoStrip(keys: KeyPlayer.shared))
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.drawsBackground = true
        scroll.backgroundColor = NSColor(white: 0.13, alpha: 1)
        scroll.documentView = EmptyHint()
        for v in [list, top, piano, scroll] as [NSView] { v.translatesAutoresizingMaskIntoConstraints = false; root.addSubview(v) }
        NSLayoutConstraint.activate([
            list.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            list.topAnchor.constraint(equalTo: root.topAnchor),
            list.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            list.widthAnchor.constraint(equalToConstant: 330),
            top.leadingAnchor.constraint(equalTo: list.trailingAnchor),
            top.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            top.topAnchor.constraint(equalTo: root.topAnchor),
            top.heightAnchor.constraint(equalToConstant: 96),
            piano.leadingAnchor.constraint(equalTo: list.trailingAnchor),
            piano.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            piano.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            piano.heightAnchor.constraint(equalToConstant: 150),
            scroll.leadingAnchor.constraint(equalTo: list.trailingAnchor),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: top.bottomAnchor),
            scroll.bottomAnchor.constraint(equalTo: piano.topAnchor),
        ])
        window.contentView = root
        window.center()

        Player.shared.hostView = { [weak self] v in self?.show(pluginView: v) }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] e in
            guard let self, e.window === self.window else { return e }
            return self.handleKey(e) ? nil : e
        }
    }

    private func show(pluginView v: NSView?) {
        guard let v else { scroll.documentView = EmptyHint(); return }
        let holder = FlippedView(frame: NSRect(origin: .zero, size: v.frame.size))
        v.frame.origin = .zero
        holder.addSubview(v)
        scroll.documentView = holder
        // Grow the window so the whole synth fits, if the screen allows.
        let want = NSSize(width: 330 + max(v.frame.width, 640) + 4, height: 96 + 150 + max(v.frame.height, 380) + 4)
        if let vis = window.screen?.visibleFrame {
            let size = NSSize(width: min(want.width, vis.width), height: min(want.height, vis.height - 30))
            if size.width > window.frame.width || size.height > window.contentLayoutRect.height {
                window.setContentSize(NSSize(width: max(size.width, window.contentLayoutRect.width), height: max(size.height, window.contentLayoutRect.height)))
                var f = window.frame
                f.origin.x = min(max(vis.minX, f.origin.x), vis.maxX - f.width)
                f.origin.y = min(max(vis.minY, f.origin.y), vis.maxY - f.height)
                window.setFrame(f, display: true)
            }
        }
        window.makeFirstResponder(nil)
    }

    private func handleKey(_ e: NSEvent) -> Bool {
        // Typing in a text box (search, or a box inside the synth) works normally.
        if let r = window.firstResponder, r is NSText || r is NSTextView {
            if e.keyCode == 53 && e.type == .keyDown { Player.shared.query = ""; window.makeFirstResponder(nil); return true }
            return false
        }
        if !e.modifierFlags.intersection([.command, .control, .option]).isEmpty { return false }
        let down = e.type == .keyDown
        switch Int(e.keyCode) {
        case 126: if down { Player.shared.stepSynth(-1) }; return true   // up
        case 125: if down { Player.shared.stepSynth(1) }; return true    // down
        case 123: if down { Player.shared.stepPreset(-1) }; return true  // left
        case 124: if down { Player.shared.stepPreset(1) }; return true   // right
        default: break
        }
        return KeyPlayer.shared.handle(code: Int(e.keyCode), down: down, rep: down && e.isARepeat, send: Player.shared.send)
    }

    func show(select key: String?) {
        NSApp.setActivationPolicy(.regular)
        if let key { Player.shared.select(key: key) }
        else if Player.shared.unit == nil, let last = UserDefaults.standard.string(forKey: "lastSynth"), Player.shared.component(last) != nil {
            Player.shared.select(key: last)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        Player.shared.close()
        NSApp.setActivationPolicy(.accessory)
    }
    func windowDidResignKey(_ notification: Notification) { KeyPlayer.shared.allOff(send: Player.shared.send) }
}

final class FlippedView: NSView { override var isFlipped: Bool { true } }

final class EmptyHint: NSHostingView<AnyView> {
    convenience init() {
        self.init(rootView: AnyView(
            VStack(spacing: 14) {
                Text("🎹").font(.system(size: 70))
                Text("Pick a synth on the left").font(.system(size: 26, weight: .bold, design: .rounded))
                Text("Its screen shows up here.").font(.system(size: 18, design: .rounded)).opacity(0.7)
            }.foregroundColor(.white).frame(width: 700, height: 420)))
        frame = NSRect(x: 0, y: 0, width: 700, height: 420)
    }
}

// MARK: - Views

struct SynthListView: View {
    @ObservedObject var player: Player
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass").font(.system(size: 20, weight: .bold))
                TextField("Find a synth…", text: $player.query)
                    .textFieldStyle(.plain).font(.system(size: 22, weight: .semibold, design: .rounded))
            }
            .padding(12).background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.10)))
            Text("↑ ↓ = next synth").font(.system(size: 14, weight: .bold, design: .rounded)).opacity(0.6)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        let list = player.filtered
                        let searching = !player.query.trimmingCharacters(in: .whitespaces).isEmpty
                        ForEach(Array(list.enumerated()), id: \.element) { i, c in
                            if !searching, !player.favorites.contains(componentKey(c)), let f = knownFamily(c.name),
                               i == 0 || knownFamily(list[i - 1].name) != f || player.favorites.contains(componentKey(list[i - 1])) {
                                Text(f).font(.system(size: 16, weight: .heavy, design: .rounded)).tracking(0.8)
                                    .foregroundColor(Color(red: 0, green: 0.75, blue: 0.9))
                                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10).padding(.leading, 6)
                            }
                            SynthRow(c: c, player: player).id(componentKey(c))
                        }
                    }.padding(.horizontal, 4)
                }
                .onChange(of: player.currentKey) { k in if let k { withAnimation { proxy.scrollTo(k, anchor: .center) } } }
            }
            Text("\(player.instruments.count) synths found").font(.system(size: 13, design: .rounded)).opacity(0.5)
        }
        .padding(14)
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.07))
    }
}

struct SynthRow: View {
    let c: AVAudioUnitComponent
    @ObservedObject var player: Player
    var body: some View {
        let key = componentKey(c)
        let sel = key == player.currentKey
        let fav = player.favorites.contains(key)
        HStack(spacing: 10) {
            Group {
                Image(nsImage: synthIcon(c)).resizable().frame(width: 34, height: 34)
            }.frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(displayName(c.name)).font(.system(size: 18, weight: .bold, design: .rounded)).tracking(0.5).lineLimit(1)
                Text(c.manufacturerName).font(.system(size: 13, weight: .medium, design: .rounded)).opacity(0.65).lineLimit(1)
            }
            Spacer()
            Button { player.toggleFavorite(key) } label: {
                Text(fav ? "★" : "☆").font(.system(size: 22)).foregroundColor(fav ? .yellow : .white.opacity(0.4))
            }.buttonStyle(.plain).help("Keep at the top")
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12).fill(sel ? Color(red: 0, green: 0.7, blue: 0.85) : Color.white.opacity(0.05)))
        .contentShape(Rectangle())
        .onTapGesture {
            NSApp.keyWindow?.makeFirstResponder(nil)
            player.select(key: key)
        }
    }
}

struct TopBarView: View {
    @ObservedObject var player: Player
    @ObservedObject var keys: KeyPlayer
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                Text(player.current.map { "🎹 \($0.name)" } ?? "🎹 Synth Player")
                    .font(.system(size: 28, weight: .heavy, design: .rounded)).lineLimit(1)
                if player.loading { ProgressView().controlSize(.small) }
                Spacer()
                HStack(spacing: 6) {
                    Text("🔈").font(.system(size: 18))
                    Slider(value: $player.volume, in: 0...1).frame(width: 120)
                }
            }
            HStack(spacing: 10) {
                if !player.presets.isEmpty {
                    big("◀") { player.stepPreset(-1) }
                    Menu(player.presetIndex >= 0 ? player.presets[player.presetIndex].name : "Patches (\(player.presets.count))") {
                        ForEach(Array(player.presets.enumerated()), id: \.offset) { i, p in Button(p.name) { player.choosePreset(i) } }
                    }.frame(maxWidth: 260)
                    big("▶") { player.stepPreset(1) }
                }
                big("💾 Save sound") { player.askAndSave() }.disabled(player.unit == nil)
                Menu("📂 My sounds (\(player.savedSounds.count))") {
                    if player.savedSounds.isEmpty { Text("Nothing saved yet") }
                    ForEach(player.savedSounds, id: \.self) { s in Button(s) { player.loadSound(named: s) } }
                }.frame(maxWidth: 200).disabled(player.unit == nil)
                Spacer()
                Text(player.status).font(.system(size: 14, weight: .medium, design: .rounded)).opacity(0.75).lineLimit(1)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(white: 0.10))
    }
    func big(_ t: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Text(t).font(.system(size: 16, weight: .bold, design: .rounded)).padding(.horizontal, 10).padding(.vertical, 5) }
            .buttonStyle(.bordered)
    }
}

/// On-screen piano with the laptop letter printed on each key.
struct PianoStrip: View {
    @ObservedObject var keys: KeyPlayer
    let whites: [(Int, String)] = [(0, "A"), (2, "S"), (4, "D"), (5, "F"), (7, "G"), (9, "H"), (11, "J"), (12, "K"), (14, "L"), (16, ";"), (17, "'")]
    let blacks: [(Int, String, Int)] = [(1, "W", 0), (3, "E", 1), (6, "T", 3), (8, "Y", 4), (10, "U", 5), (13, "O", 7), (15, "P", 8)]

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 18) {
                pill("Octave \(keys.octaveLabel)", "Z  X")
                pill("Loud \(keys.velocity)", "C  V")
                pill("Hold", "Space")
                pill("Patch", "←  →")
                pill("Synth", "↑  ↓")
            }
            GeometryReader { geo in
                let w = min(geo.size.width / CGFloat(whites.count), 70)
                let total = w * CGFloat(whites.count)
                ZStack(alignment: .topLeading) {
                    HStack(spacing: 0) {
                        ForEach(whites, id: \.0) { off, label in
                            keyView(off: off, label: label, black: false).frame(width: w, height: geo.size.height)
                        }
                    }
                    ForEach(blacks, id: \.0) { off, label, after in
                        keyView(off: off, label: label, black: true)
                            .frame(width: w * 0.62, height: geo.size.height * 0.6)
                            .offset(x: w * CGFloat(after + 1) - w * 0.31)
                    }
                }.frame(width: total).frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .background(Color(white: 0.07))
    }

    func pill(_ title: String, _ k: String) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 14, weight: .bold, design: .rounded))
            Text(k).font(.system(size: 13, weight: .heavy, design: .monospaced))
                .padding(.horizontal, 6).padding(.vertical, 2).background(RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(0.18)))
        }.foregroundColor(.white)
    }

    func keyView(off: Int, label: String, black: Bool) -> some View {
        let on = keys.pressed.contains(off)
        let note = noteNames[((keys.base + off) % 12 + 12) % 12]
        return ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 6)
                .fill(on ? Color(red: 0, green: 0.75, blue: 0.9) : (black ? Color(white: 0.12) : Color(white: 0.93)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.black.opacity(0.6), lineWidth: 1))
            VStack(spacing: 0) {
                Text(label).font(.system(size: black ? 15 : 20, weight: .heavy, design: .rounded))
                if !black { Text(note).font(.system(size: 11, weight: .semibold, design: .rounded)).opacity(0.6) }
            }
            .foregroundColor(black || on ? .white : .black).padding(.bottom, 6)
        }
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in keys.mouse(off: off, down: true, send: Player.shared.send) }
            .onEnded { _ in keys.mouse(off: off, down: false, send: Player.shared.send) })
    }
}
