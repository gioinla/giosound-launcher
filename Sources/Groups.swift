import SwiftUI

// One colored group in the launcher. `exact` = full app names, `keywords` = bits of names, `paths` = folders.
struct AppGroup: Identifiable, Hashable {
    let id: String
    let name: String
    let emoji: String
    let hex: UInt32
    var aliases: [String] = []
    var exact: [String] = []
    var keywords: [String] = []
    var paths: [String] = []

    var color: Color {
        Color(red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
    var isLight: Bool {
        let r = Double((hex >> 16) & 0xff), g = Double((hex >> 8) & 0xff), b = Double(hex & 0xff)
        return (0.299 * r + 0.587 * g + 0.114 * b) > 150
    }
    var textOnColor: Color { isLight ? .black : .white }
}

struct LinkDef: Codable, Hashable { var name: String; var url: String; var group: String }

let defaultLinks: [LinkDef] = [
    LinkDef(name: "ChatGPT (web)", url: "https://chatgpt.com", group: "llm"),
    LinkDef(name: "Claude (web)", url: "https://claude.ai", group: "llm"),
    LinkDef(name: "Gemini (web)", url: "https://gemini.google.com", group: "llm"),
    LinkDef(name: "DeepSeek 🇨🇳", url: "https://chat.deepseek.com", group: "llm"),
    LinkDef(name: "Kimi 🇨🇳", url: "https://www.kimi.com", group: "llm"),
    LinkDef(name: "Qwen 🇨🇳", url: "https://chat.qwen.ai", group: "llm"),
    LinkDef(name: "Grok", url: "https://grok.com", group: "llm"),
    LinkDef(name: "Perplexity", url: "https://www.perplexity.ai", group: "llm"),
    LinkDef(name: "Mistral Le Chat", url: "https://chat.mistral.ai", group: "llm"),
    LinkDef(name: "Copilot", url: "https://copilot.microsoft.com", group: "llm"),
    LinkDef(name: "Meta AI", url: "https://www.meta.ai", group: "llm"),
    LinkDef(name: "HuggingChat", url: "https://huggingface.co/chat", group: "llm"),
    LinkDef(name: "NotebookLM", url: "https://notebooklm.google.com", group: "llm"),
    LinkDef(name: "Suno", url: "https://suno.com", group: "ai"),
]

let recentGroup = AppGroup(id: "recent", name: "Most Used", emoji: "⭐️", hex: 0xFFB703, aliases: ["recent", "favorite", "favourite", "most used"])

let allGroups: [AppGroup] = [
    AppGroup(id: "llm", name: "LLMs", emoji: "🧠", hex: 0xC77DFF,
             aliases: ["llm", "llms", "chat bot", "chatbot", "chatgpt", "gpt", "chinese", "china"],
             exact: ["chatgpt", "claude", "gemini", "codex", "cursor pro", "siri ai", "deepseek", "kimi", "qwen", "doubao",
                     "perplexity", "grok", "copilot", "msty", "ollama", "lm studio", "jan", "gpt4all", "chatbox", "boltai"],
             keywords: ["gpt", "llm", "ollama", "lm studio", "copilot", "perplexity", "grok", "deepseek", "mistral", "kimi", "qwen", "msty", "llama"]),
    AppGroup(id: "ai", name: "AI Tools", emoji: "🤖", hex: 0x7B2CBF,
             aliases: ["ai", "artificial", "ai tools"],
             exact: ["elevenlabs", "suno bridge", "moises", "texttosample",
                     "dream machine", "samplab", "voiceassist", "tonalic", "craft anything", "anicraft", "artcraft launcher", "deckcraft",
                     "filmcraft", "lightcraft", "materialcraft", "pdfcraft", "photocraft", "solidcraft", "soundcraft", "texturecraft",
                     "luminar ai", "topaz gigapixel ai", "topaz photo ai", "topaz video ai", "topaz photo", "voiks", "image playground"],
             keywords: [" ai "]),
    AppGroup(id: "player", name: "Play Synths", emoji: "🎛️", hex: 0x00B4D8,
             aliases: ["play", "player", "plugin", "plugins", "instrument", "instruments", "vst", "au"]),
    AppGroup(id: "daw", name: "DAWs", emoji: "🎚️", hex: 0xF3722C,
             aliases: ["daw", "daws", "record", "recording", "studio"],
             exact: ["ableton live 12 suite", "ableton live 13 beta", "logic pro", "logic pro creator studio", "pro tools", "reaper",
                     "reason 12", "reason 14", "reason companion", "garageband", "luna", "wavelab 13", "wavelab go", "ripx daw", "max",
                     "spectralayers 13", "izotope rx 11 audio editor"],
             keywords: ["ableton", "logic pro", "bitwig", "cubase", "nuendo", "studio one", "fl studio", "pro tools"]),
    AppGroup(id: "synth", name: "Synth Apps", emoji: "🎹", hex: 0x3A86FF,
             aliases: ["synth", "synths", "synthesizer", "synthesizers", "keys", "keyboard"],
             exact: ["omnisphere", "keyscape", "trilian", "vital", "surge xt", "dexed", "helm", "massive", "massive x", "fm8", "absynth 5",
                     "absynth 6", "pigments", "chipsounds", "chipspeech", "chipsynth c64", "chipsynth md", "chipsynth opmz", "chipsynth ops7",
                     "ro-mono-101", "ro-mono-303", "ob-poly-xp", "ko-mono-20", "ac-digital-vc", "synth81z", "sunrizer", "model d", "model 15",
                     "animoog z", "ba-1", "jv880", "retromulator", "88emuplayer", "silver-k", "ms2000r", "triplex-d-330", "triplex-x-330",
                     "osirus", "ostirus", "vavra", "xenia", "je8086", "nodalred2x", "jade", "ol-3s", "wave emulation", "vintage emulator studio",
                     "gearmulator md", "gearmulator mm", "resonarium", "aquarius", "reaktor 6", "komplete kontrol", "freak", "xpand!2",
                     "mini grand", "structure", "vacuum", "jc303"],
             keywords: ["synth", "poly", "mono-", "moog", "juno", "jup", "prophet", "emulator"],
             paths: ["/Arturia/"]),
    AppGroup(id: "drums", name: "Drums & Beats", emoji: "🥁", hex: 0xE63946,
             aliases: ["drum", "drums", "beat", "beats", "kick", "groove"],
             exact: ["al-drums-16", "al-drums-16b", "em-drums-d", "ro-drums-808", "ro-drums-909", "chowkick", "bfdplayer", "playbeat 3",
                     "playbeat 4", "stylusrmx", "analog rytm", "beat scholar-mas", "loopmix", "loopy hd", "sektor", "battery 4", "boom"],
             keywords: ["drum", "beat", "kick", "808", "909"]),
    AppGroup(id: "samplers", name: "Samplers", emoji: "🎻", hex: 0x2EC4B6,
             aliases: ["sampler", "samplers", "orchestra", "strings", "kontakt"],
             exact: ["kontakt 8", "falcon", "uvi player", "sine player", "vienna ensemble", "vienna ensemble pro", "vienna synchron player",
                     "soundpaint", "soundpaint editor", "decentsampler", "sfz studio", "unify2", "labs", "trigger instrument editor", "recycle",
                     "mndala 2", "creator tools"],
             keywords: ["sampler", "kontakt", "orchestra", "vienna"]),
    AppGroup(id: "fx", name: "Effects", emoji: "🎧", hex: 0x80B918,
             aliases: ["effect", "effects", "fx", "mix", "mixing", "master", "mastering", "vocal"],
             exact: ["airwindows consolidated", "gatelab", "gatelab 2", "filterstep", "panflow", "choroboros", "freezr", "lurssen mastering console",
                     "smooth operator pro", "guitar rig 5", "guitar rig 6", "guitar rig 7", "knight phase 74", "knight space 74", "blue cat's freeceiver",
                     "blue cat's patchwork", "fxcore", "surge xt effects", "sound grinder", "sound particles 3", "resonarium effect", "candyverb",
                     "digispace", "parallelogram", "profligacy", "infinitone 2", "al-fx-quadgt", "walkmix player", "revoice pro", "melodyne",
                     "izotope audiolens", "mela", "binaural renderer for apple music", "translator 7", "plugoff", "raum", "replika", "replika xt",
                     "choral", "phasis", "flair", "dirt", "bite", "rc 24", "rc 48", "driver", "enhanced eq", "passive eq",
                     "solid bus comp fx", "solid dynamics fx", "solid eq fx"],
             keywords: ["verb", "delay", "compress", "eq", "mix", "master", "fx", "effect", "echo"]),
    AppGroup(id: "tools", name: "Music Tools", emoji: "🧰", hex: 0xFFD60A,
             aliases: ["tools", "midi", "chords", "audio setup", "interface"],
             exact: ["scaler 3", "chordjam", "riffer", "midikeys", "midiquest12pro", "sequencair", "loopback", "totalmix", "fireface usb settings",
                     "uad console", "uad meter & control panel", "soundid reference", "soundid reference measure", "soundflow", "elgato wave link",
                     "elgato stream deck", "audio hijack", "forte!", "neverecall", "overbridge engine", "overbridge control panel", "m-flasher",
                     "t-1 config", "audiofuse control center", "listento", "plugin station", "silver-k wave rom builder", "lghub", "openrb-338",
                     "controller editor", "audio midi setup", "voicememos", "rme usb series flash tool"],
             keywords: ["midi", "chord", "tuner", "flasher"]),
    AppGroup(id: "video", name: "Video & Photo", emoji: "🎬", hex: 0xF15BB5,
             aliases: ["video", "videos", "photo", "photos", "film", "edit video", "picture", "pictures", "3d"],
             exact: ["davinci resolve", "davinci resolve studio", "final cut pro", "final cut pro creator studio", "motion", "compressor", "capcut",
                     "screenflow", "descript", "blender", "affinity photo", "pixelmator pro creator studio", "luminar 4", "insta360 studio",
                     "insta360player", "canva", "frame.io", "frame.io transfer", "braw toolbox", "blackmagic raw player", "blackmagic proxy generator",
                     "effect house", "mflare", "mobject", "mflare converter", "mfpsconverter", "xnconvert", "wondershare uniconverter 17 (1)",
                     "mimeo photos", "eos webcam utility pro", "maxon", "framer", "photo booth", "photos", "imovie", "quicktime player",
                     "fxfactory", "image capture", "fairlight studio utility", "davinci remote monitor"],
             keywords: ["video", "photo", "film", "camera", "resolve", "image", "movie"]),
    AppGroup(id: "write", name: "Writing & Office", emoji: "✍️", hex: 0xE9ECEF,
             aliases: ["write", "writing", "word", "words", "docs", "document", "office", "type", "text", "slides", "spreadsheet"],
             exact: ["pages", "pages creator studio", "microsoft word", "google docs", "docs", "keynote", "keynote creator studio",
                     "microsoft powerpoint", "numbers", "numbers creator studio", "microsoft excel", "google sheets", "sheets", "google slides",
                     "slides", "textedit", "notes", "notion", "preview", "stickies", "journal", "freeform", "reminders", "calendar"],
             keywords: ["word", "docs", "write", "notes", "pdf"]),
    AppGroup(id: "web", name: "Web & Chat", emoji: "💬", hex: 0x4CC9F0,
             aliases: ["web", "internet", "browser", "chat", "email", "mail", "message", "messages", "stream"],
             exact: ["google chrome", "safari", "duckduckgo", "slack", "discord", "whatsapp", "zoom.us", "zoom", "gmail", "microsoft outlook",
                     "mail", "messages", "facetime", "spotify", "tidal", "youtube", "music", "dropbox", "google drive", "onedrive", "megasync",
                     "gumroad", "github desktop", "prime video", "pockettube", "tv", "podcasts", "phone", "iphone mirroring"],
             keywords: ["chrome", "mail", "chat", "browser"]),
    AppGroup(id: "me", name: "Made by Me", emoji: "🌟", hex: 0xFFC300,
             aliases: ["me", "mine", "my apps", "gio", "giosound"],
             exact: ["br41nrod", "c0pyc4t", "cl0n3", "emxp", "h4nd link", "m1cr0", "pump3", "r3pl1c4", "r3w1nd", "sl1d3", "str34m1x",
                     "sync0p", "t0x1c", "v0ln4", "v0lt", "p0rt4l", "gio creative ledger", "giosound studio assistant", "giosound swoop"],
             keywords: ["giosound"]),
    AppGroup(id: "installers", name: "Installers", emoji: "🔑", hex: 0x8D99AE,
             aliases: ["install", "installer", "installers", "license", "account", "update", "manager"],
             exact: ["native access", "arturia software center", "ilok license manager", "license control center", "waves central",
                     "softube central", "ua connect", "ik product manager", "roland cloud manager", "izotope product portal", "uvi portal",
                     "steinberg activation manager", "steinberg library manager", "steinberg download assistant", "ew installation center",
                     "vienna assistant", "spitfire audio", "output hub", "steven slate audio center", "audiothing plugin manager",
                     "baby audio manager", "devious machines software manager", "tus plugin manager.", "tus plugin manager",
                     "massey plugins aax installer", "soundid download manager", "soundpaint downloader", "inmusic software center",
                     "pa-installationmanager", "minstaller", "authorization manager", "authorizer", "install assistant",
                     "digital rebellion app launcher", "digital rebellion software update", "task scheduler", "pfs app", "app store",
                     "ntkdaemon", "vienna ensemble service", "vienna ensemble pro server", "vienna ensemble pro au3"],
             keywords: ["installer", "install", "manager", "license", "activation", "download", "portal", "updater", "authoriz", "uninstall"]),
    AppGroup(id: "other", name: "Everything Else", emoji: "📦", hex: 0x6C757D, aliases: ["other", "else", "misc"]),
]

// Order rules are checked in (most specific first). Display order is `allGroups`.
let matchOrder = ["me", "installers", "llm", "ai", "daw", "drums", "synth", "samplers", "fx", "tools", "video", "write", "web"]

func groupFor(name: String, path: String, overrides: [String: String]) -> String {
    if let o = overrides[path] ?? overrides[name] { return o }
    let n = name.lowercased()
    for g in allGroups where g.exact.contains(n) { return g.id }
    for id in matchOrder {
        guard let g = allGroups.first(where: { $0.id == id }) else { continue }
        if g.paths.contains(where: { path.contains($0) }) { return g.id }
        if g.keywords.contains(where: { (" " + n + " ").contains($0) }) { return g.id }
    }
    return "other"
}

// MARK: - App scanning

func scanApps() -> [(name: String, path: String)] {
    let fm = FileManager.default
    let home = fm.homeDirectoryForCurrentUser.path
    let roots = ["/Applications", home + "/Applications", "/System/Applications", "/System/Applications/Utilities"]
    let skipFolders = ["Red Giant FxPlug", "Avid_Uninstallers", "Python 3.13", "Utilities"]
    var out: [(String, String)] = []
    var seen = Set<String>()

    func walk(_ dir: String, depth: Int) {
        guard let items = try? fm.contentsOfDirectory(atPath: dir) else { return }
        for item in items.sorted() {
            let p = dir + "/" + item
            if item.hasSuffix(".app") {
                let name = String(item.dropLast(4))
                let low = name.lowercased()
                if low.contains("uninstall") || low == "gio launcher" { continue }
                if seen.insert(low).inserted { out.append((name, p)) }
            } else if depth < 3 {
                if skipFolders.contains(item) && depth == 0 && dir != "/System/Applications" { continue }
                if item.contains(".before-") || item.hasSuffix(".old") { continue }
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: p, isDirectory: &isDir), isDir.boolValue { walk(p, depth: depth + 1) }
            }
        }
    }
    for r in roots { walk(r, depth: r.hasSuffix("Utilities") ? 2 : 0) }
    if seen.insert("finder").inserted { out.append(("Finder", "/System/Library/CoreServices/Finder.app")) }
    return out
}

// MARK: - Forgiving search (made for dyslexia: typos, swapped letters, sound-alike spelling)

func norm(_ s: String) -> [Character] { Array(s.lowercased().filter { $0.isLetter || $0.isNumber }) }

// Sound-skeleton: "omnisfear" and "omnisphere" both become "omnsfr".
func skel(_ s: String) -> [Character] {
    var x = s.lowercased().filter { $0.isLetter }
    for (a, b) in [("ph", "f"), ("ck", "k"), ("gh", "g"), ("qu", "kw"), ("c", "k"), ("q", "k"), ("z", "s"), ("x", "ks"), ("y", "i"), ("w", "v")] {
        x = x.replacingOccurrences(of: a, with: b)
    }
    var out: [Character] = []
    for (i, c) in x.enumerated() {
        if i > 0 && "aeiou".contains(c) { continue }
        if out.last == c { continue }
        out.append(c)
    }
    return out
}

// Smallest edit distance between q and any piece of t (swapped letters count as 1).
func approxDist(_ q: [Character], _ t: [Character]) -> Int {
    let m = q.count, n = t.count
    if n == 0 { return m }
    var d = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
    for i in 0...m { d[i][0] = i }
    for i in 1...m {
        for j in 1...n {
            let cost = q[i - 1] == t[j - 1] ? 0 : 1
            var v = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
            if i > 1 && j > 1 && q[i - 1] == t[j - 2] && q[i - 2] == t[j - 1] { v = min(v, d[i - 2][j - 2] + 1) }
            d[i][j] = v
        }
    }
    return (0...n).map { d[m][$0] }.min() ?? m
}

func fuzzyScore(_ q: [Character], _ t: [Character]) -> Int? {
    guard !q.isEmpty, !t.isEmpty else { return nil }
    let qs = String(q), ts = String(t)
    let len = min(t.count, 100)
    if ts.hasPrefix(qs) { return 1000 - len }
    if ts.contains(qs) { return 800 - len }
    if q.count < 3 { return nil }
    var i = 0
    for c in t where i < q.count && c == q[i] { i += 1 }
    if i == q.count && q.count >= 4 { return 600 - len }
    let allowed = q.count <= 4 ? 1 : (q.count <= 7 ? 2 : 3)
    let dist = approxDist(q, t)
    return dist <= allowed ? 450 - dist * 60 - len / 4 : nil
}

func searchScore(query: String, name: String) -> Int? {
    let qn = norm(query)
    var best = fuzzyScore(qn, norm(name)) ?? -1
    let qk = skel(query)
    if qk.count >= 3, let s = fuzzyScore(qk, skel(name)) { best = max(best, s - 150) }
    return best >= 0 ? best : nil
}
