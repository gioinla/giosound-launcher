import AppKit
import SwiftUI

struct AppItem: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String?
    let url: String?
    let auKey: String?
    var group: String
}

struct Settings: Codable {
    var overrides: [String: String] = [:]
    var usage: [String: Int] = [:]
    var hidden: [String] = []
    var links: [LinkDef] = defaultLinks
    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        overrides = try c.decodeIfPresent([String: String].self, forKey: .overrides) ?? [:]
        usage = try c.decodeIfPresent([String: Int].self, forKey: .usage) ?? [:]
        hidden = try c.decodeIfPresent([String].self, forKey: .hidden) ?? []
        links = try c.decodeIfPresent([LinkDef].self, forKey: .links) ?? defaultLinks
    }
}

final class Store: ObservableObject {
    @Published var apps: [AppItem] = []
    @Published var selected = "llm"
    @Published var query = ""
    @Published var focusTick = 0
    var settings = Settings()
    var icons: [String: NSImage] = [:]
    let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/GioLauncher")
    var settingsURL: URL { dir.appendingPathComponent("settings.json") }

    init() { load(); rescan() }

    func load() {
        if let d = try? Data(contentsOf: settingsURL), let s = try? JSONDecoder().decode(Settings.self, from: d) { settings = s }
        // Always keep the built-in web links up to date (new ones get added, groups follow the built-in list).
        for l in defaultLinks {
            if let i = settings.links.firstIndex(where: { $0.url == l.url }) { settings.links[i] = l } else { settings.links.append(l) }
        }
    }
    func save() {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(settings) { try? d.write(to: settingsURL) }
    }

    func rescan() {
        let overrides = settings.overrides, hidden = Set(settings.hidden), links = settings.links
        DispatchQueue.global(qos: .userInitiated).async {
            var items = scanApps().map { AppItem(id: $0.path, name: $0.name, path: $0.path, url: nil, auKey: nil,
                                                 group: groupFor(name: $0.name, path: $0.path, overrides: overrides)) }
            // If a real app with the same name is installed, skip its web link (no doubles).
            let appNames = Set(items.map { norm($0.name) })
            items += links.filter { l in
                let base = norm(l.name.unicodeScalars.filter { $0.isASCII }.map(String.init).joined())
                return !appNames.contains(base)
            }.map { AppItem(id: $0.url, name: $0.name, path: nil, url: $0.url, auKey: nil, group: overrides[$0.url] ?? $0.group) }
            DispatchQueue.main.async {
                let synths = Player.shared.instruments.map { c -> AppItem in
                    let k = componentKey(c)
                    return AppItem(id: "au:" + k, name: c.name, path: nil, url: nil, auKey: k, group: "player")
                }
                self.apps = (items + synths).filter { !hidden.contains($0.id) }
            }
        }
    }

    var sidebar: [AppGroup] { [recentGroup] + allGroups }
    func group(_ id: String) -> AppGroup { sidebar.first { $0.id == id } ?? allGroups.last! }
    func count(_ id: String) -> Int {
        id == "recent" ? min(30, apps.filter { (settings.usage[$0.id] ?? 0) > 0 }.count) : apps.filter { $0.group == id }.count
    }

    var visible: [AppItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty { return search(q) }
        if selected == "recent" {
            return apps.filter { (settings.usage[$0.id] ?? 0) > 0 }
                .sorted { (settings.usage[$0.id] ?? 0) > (settings.usage[$1.id] ?? 0) }.prefix(30).map { $0 }
        }
        return apps.filter { $0.group == selected }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func search(_ q: String) -> [AppItem] {
        let qn = String(norm(q))
        var groupScore: [String: Int] = [:]
        for g in allGroups {
            for a in [g.name] + g.aliases {
                let an = String(norm(a))
                if an == qn { groupScore[g.id] = 950 }
                else if qn.count >= 2 && an.hasPrefix(qn) { groupScore[g.id] = max(groupScore[g.id] ?? 0, 300) }
            }
        }
        var scored: [(AppItem, Int)] = []
        for a in apps {
            var best = searchScore(query: q, name: a.name) ?? -1
            if let gs = groupScore[a.group] { best = max(best, gs) }
            if best >= 0 { scored.append((a, best + min(settings.usage[a.id] ?? 0, 50))) }
        }
        return scored.sorted { $0.1 > $1.1 || ($0.1 == $1.1 && $0.0.name < $1.0.name) }.prefix(90).map { $0.0 }
    }

    func icon(_ a: AppItem) -> NSImage? {
        if let i = icons[a.id] { return i }
        var img: NSImage?
        if let p = a.path, bundleHasRealIcon(p) { img = NSWorkspace.shared.icon(forFile: p) }
        else if let k = a.auKey, let c = Player.shared.component(k) { img = synthIcon(c) }
        if img == nil {
            let g = allGroups.first { $0.id == a.group } ?? allGroups.last!
            img = artIcon(name: a.name.replacingOccurrences(of: " (web)", with: ""), groupID: g.id, hex: g.hex)
        }
        icons[a.id] = img
        return img
    }

    func open(_ a: AppItem) {
        settings.usage[a.id, default: 0] += 1
        save()
        AppDelegate.shared.hideLauncher()
        // Open on the next turn so the launcher is fully gone first (no see-through overlap).
        DispatchQueue.main.async { self.launch(a) }
    }

    private func launch(_ a: AppItem) {
        if let k = a.auKey { AppDelegate.shared.showPlayer(select: k); return }
        if let p = a.path {
            let cfg = NSWorkspace.OpenConfiguration(); cfg.activates = true
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: p), configuration: cfg)
        } else if let u = a.url, let url = URL(string: u) {
            NSWorkspace.shared.open(url)
        }
    }

    func openFirst() { if let a = visible.first { open(a) } }

    func move(_ a: AppItem, to g: String) {
        settings.overrides[a.id] = g
        save()
        if let i = apps.firstIndex(of: a) { apps[i].group = g }
    }
    func hide(_ a: AppItem) {
        settings.hidden.append(a.id); save()
        apps.removeAll { $0.id == a.id }
    }
}

// MARK: - Views

/// Warm off-white: dyslexia style guides advise against harsh pure white on black.
let softWhite = Color(red: 0.98, green: 0.96, blue: 0.91)

struct LauncherView: View {
    @ObservedObject var store: Store
    @ObservedObject var gkeys = GlobalKeys.shared
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass").font(.system(size: 26, weight: .bold))
                    TextField("Type a name — spelling doesn't matter", text: $store.query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .focused($searchFocused)
                        .onSubmit { store.openFirst() }
                }
                .padding(.horizontal, 20).padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.12)))

                bigButton("🎛️ Play Synths", Color(red: 0, green: 0.7, blue: 0.85)) { AppDelegate.shared.hideLauncher(); AppDelegate.shared.showPlayer(select: nil) }
                bigButton(gkeys.on ? "🎹 Keys ON" : "🎹 Keys OFF", gkeys.on ? .green : Color.white.opacity(0.25)) { gkeys.toggle() }
                    .help("Play your standalone synths and DAWs with the laptop keys (Control+Option+K)")
            }
            HStack(alignment: .top, spacing: 18) {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(Array(store.sidebar.enumerated()), id: \.element.id) { i, g in groupButton(g, number: i + 1) }
                    }
                }.frame(width: 270)
                VStack(alignment: .leading, spacing: 12) {
                    header
                    ScrollView {
                        let items = store.visible
                        if items.isEmpty {
                            Text(store.query.isEmpty ? "Apps you open will show up here." : "Nothing found. Try fewer letters.")
                                .font(.system(size: 22, weight: .semibold, design: .rounded)).opacity(0.7).padding(.top, 40)
                        }
                        let sections = store.query.isEmpty && store.selected != "recent"
                            ? familySections(items) : [FamilySection(id: "all", title: nil, items: items)]
                        LazyVStack(alignment: .leading, spacing: 10) {
                            ForEach(sections) { sec in
                                if let t = sec.title { familyHeader(t, count: sec.items.count) }
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 14)], spacing: 14) {
                                    ForEach(sec.items) { a in
                                        Tile(app: a, group: store.group(a.group), store: store, first: !store.query.isEmpty && a.id == items.first?.id,
                                             label: shortName(a.name, strip: sec.strip))
                                    }
                                }
                                .padding(sec.title == nil ? 0 : 10)
                                .background(sec.title == nil ? nil : RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.06)))
                            }
                        }.padding(4)
                    }
                }
            }
        }
        .padding(28)
        .foregroundColor(softWhite)
        .background(Color.black.opacity(0.35))
        .onReceive(store.$focusTick) { _ in DispatchQueue.main.async { searchFocused = true } }
        .background(shortcuts)
    }

    var header: some View {
        let g = store.query.isEmpty ? store.group(store.selected) : nil
        return HStack(spacing: 12) {
            Text(g.map { "\($0.emoji)  \($0.name)" } ?? "🔎  Results for “\(store.query)”")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundColor(g?.color ?? .white)
            Spacer()
            if !store.query.isEmpty { Text("Press Return to open the first one").font(.system(size: 16, weight: .semibold, design: .rounded)).opacity(0.7) }
        }
    }

    func familyHeader(_ t: String, count: Int) -> some View {
        let c = store.group(store.selected).color
        return HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 6, height: 26)
            Text(t).font(.system(size: 21, weight: .heavy, design: .rounded)).tracking(0.8).foregroundColor(c)
            Text("\(count)").font(.system(size: 15, weight: .bold, design: .rounded)).opacity(0.6)
        }.padding(.top, 10).padding(.leading, 4)
    }

    // Command + 1…9 jumps to a group.
    var shortcuts: some View {
        ZStack {
            ForEach(Array(store.sidebar.prefix(9).enumerated()), id: \.offset) { i, g in
                Button("") { store.query = ""; store.selected = g.id }
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                    .opacity(0)
            }
        }
    }

    func groupButton(_ g: AppGroup, number: Int) -> some View {
        let sel = store.query.isEmpty && store.selected == g.id
        return Button { store.query = ""; store.selected = g.id } label: {
            HStack(spacing: 12) {
                Text(g.emoji).font(.system(size: 26))
                Text(g.name).font(.system(size: 19, weight: .bold, design: .rounded)).tracking(0.4).lineLimit(1)
                Spacer()
                Text("\(store.count(g.id))").font(.system(size: 14, weight: .bold, design: .rounded)).opacity(0.75)
            }
            .foregroundColor(sel ? g.textOnColor : .white)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 14).fill(sel ? g.color : g.color.opacity(0.16)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(g.color, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(number <= 9 ? "Command + \(number)" : "")
    }

    func bigButton(_ t: String, _ c: Color, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.system(size: 20, weight: .heavy, design: .rounded))
                .padding(.horizontal, 18).padding(.vertical, 16)
                .background(RoundedRectangle(cornerRadius: 16).fill(c))
                .foregroundColor(.white)
        }.buttonStyle(.plain)
    }
}

struct Tile: View {
    let app: AppItem
    let group: AppGroup
    @ObservedObject var store: Store
    let first: Bool
    var label: String? = nil

    var body: some View {
        Button { store.open(app) } label: {
            VStack(spacing: 8) {
                SwiftUI.Group {
                    if let img = store.icon(app) { Image(nsImage: img).resizable().aspectRatio(contentMode: .fit) }
                    else { Text(app.url != nil ? "🌐" : "🎹").font(.system(size: 50)) }
                }.frame(width: 72, height: 72)
                Text(label ?? displayName(app.name))
                    .font(.system(size: 16, weight: .bold, design: .rounded)).tracking(0.9)
                    .lineSpacing(3)
                    .multilineTextAlignment(.center).lineLimit(2)
                    .frame(height: 46, alignment: .top)
            }
            .foregroundColor(softWhite)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14).padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 16).fill(group.color.opacity(0.22)))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(first ? Color.white : group.color.opacity(0.9), lineWidth: first ? 4 : 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(app.name)
        .contextMenu {
            Menu("Move to group") {
                ForEach(allGroups.filter { $0.id != "player" }) { g in Button("\(g.emoji)  \(g.name)") { store.move(app, to: g.id) } }
            }
            if let p = app.path { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: p)]) } }
            Button("Hide this") { store.hide(app) }
        }
    }
}

// MARK: - The floating panel

final class LauncherPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

struct BadgeView: View {
    @ObservedObject var g = GlobalKeys.shared
    @ObservedObject var k = KeyPlayer.shared
    var body: some View {
        VStack(spacing: 4) {
            if g.waitingForPermission {
                Text("🎹 Turn on “Giosound Launcher” in the Accessibility list that just opened").font(.system(size: 18, weight: .heavy, design: .rounded))
                Text("Then Play Keys turns on by itself.").font(.system(size: 14, weight: .semibold, design: .rounded)).opacity(0.85)
            } else {
                Text(g.paused ? "🎹 KEYS PAUSED" : "🎹 KEYS ON  ·  \(k.octaveLabel)  ·  loud \(k.velocity)  ·  Esc = off")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                Text("Z X octave    C V loud    Space hold").font(.system(size: 14, weight: .semibold, design: .rounded)).opacity(0.85)
            }
        }
        .foregroundColor(.white)
        .padding(.horizontal, 22).padding(.vertical, 12)
        .background(Capsule().fill(Color(red: 0.05, green: 0.55, blue: 0.25)))
        .fixedSize()
    }
}
