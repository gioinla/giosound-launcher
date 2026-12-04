import Foundation

// Puts look-alike things next to each other: every 303, every 808, every Juno, every "Augmented …".
// (Chunking + grouping by closeness: people find things faster in small labeled clusters.)

/// Famous machines. First match wins, so more specific ones come first.
let knownFamilies: [(label: String, tokens: [String])] = [
    ("TB-303 bass", ["303", "tb3", "abl3", "phoscyon", "acid"]),
    ("TR-808 drums", ["808"]),
    ("TR-909 drums", ["909"]),
    ("TR-606 drums", ["606"]),
    ("TR-707 / 727", ["707", "727"]),
    ("SH-101", ["101", "sh1"]),
    ("Juno", ["juno", "106"]),
    ("Jupiter", ["jupiter", "jup8", "jup-8"]),
    ("JX / JD / JV", ["jx3p", "jx8p", "jx", "jd800", "jd-800", "jd", "jv"]),
    ("D-50", ["d50", "d-50"]),
    ("Minimoog", ["minimoog", "mini v", "miniv", "model d", "model-d"]),
    ("Moog", ["moog", "memorymoog", "modular v", "matriarch", "subsequent"]),
    ("Prophet", ["prophet", "pro-5", "pro5", "sequential"]),
    ("Oberheim", ["oberheim", "ob-x", "obx", "ob-6", "ob6", "sem", "matrix"]),
    ("DX7 / FM", ["dx7", "dx", "fm8", "fm "]),
    ("CS-80", ["cs-80", "cs80"]),
    ("MS-20 / Korg", ["ms-20", "ms20", "polysix", "mono/poly", "monopoly", "m1", "wavestation", "korg"]),
    ("ARP", ["2600", "arp", "odyssey", "solina"]),
    ("Buchla", ["buchla", "easel"]),
    ("Mellotron", ["mellotron", "chamberlin"]),
    ("Keys & pianos", ["rhodes", "wurli", "piano", "stage-73", "clavinet", "clav"]),
    ("Organs", ["b-3", "b3", "organ", "vox continental", "farfisa"]),
    ("Samplers (vintage)", ["emulator", "fairlight", "cmi", "mpc", "sp-1200", "sp1200", "s950", "s1000"]),
    ("Chip / 8-bit", ["chip", "c64", "sid", "nes", "gameboy"]),
]

private func lowerName(_ s: String) -> String { " " + s.lowercased() + " " }

/// The family a name belongs to, if it's a famous machine.
func knownFamily(_ name: String) -> String? {
    let n = lowerName(name)
    let flat = n.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: "_", with: "")
    for f in knownFamilies {
        for t in f.tokens {
            let tt = t.trimmingCharacters(in: .whitespaces)
            // Short tokens must stand alone ("jx" shouldn't match "jxyz"); digits can sit next to letters ("tr808").
            if tt.count <= 3 && !tt.allSatisfy(\.isNumber) {
                let pattern = "(^|[^a-z0-9])" + NSRegularExpression.escapedPattern(for: tt) + "([^a-z]|$)"
                if n.range(of: pattern, options: .regularExpression) != nil { return f.label }
            } else if n.contains(tt) || flat.contains(tt.replacingOccurrences(of: "-", with: "")) {
                return f.label
            }
        }
    }
    return nil
}

/// First word ("Augmented", "chipsynth", "Gatelab", "Guitar Rig 6" -> "guitar") used when names share a brand/product line.
func firstWord(_ name: String) -> String {
    let words = name.lowercased().split(whereSeparator: { " -_.:(".contains($0) })
    guard var w = words.first.map(String.init) else { return name.lowercased() }
    while let last = w.last, last.isNumber { w.removeLast() }          // "gatelab2" -> "gatelab"
    if w.count <= 2, words.count > 1 { w += " " + words[1] }          // "al-drums" stays apart from "al-fx"
    return w
}

struct FamilySection: Identifiable {
    let id: String
    let title: String?      // nil = loose items with no family
    let items: [AppItem]
    var strip: String? = nil   // word to leave off each name inside this family ("Augmented")
}

/// "Augmented BRASS" shown under the "Augmented" label -> "Brass".
func shortName(_ name: String, strip: String?) -> String {
    guard let p = strip, name.lowercased().hasPrefix(p.lowercased()) else { return displayName(name) }
    let rest = name.dropFirst(p.count).trimmingCharacters(in: CharacterSet(charactersIn: " -_:"))
    return rest.count >= 2 ? displayName(rest) : displayName(name)
}

/// The whole words every name starts with: ["Guitar Rig 5", "Guitar Rig 6"] -> "Guitar Rig".
func sharedWords(_ names: [String]) -> String? {
    guard var p = names.first.map(Array.init) else { return nil }
    for n in names.dropFirst() {
        let a = Array(n)
        var i = 0
        while i < p.count, i < a.count, String(p[i]).lowercased() == String(a[i]).lowercased() { i += 1 }
        p = Array(p.prefix(i))
    }
    let seps: Set<Character> = [" ", "-", "_", ".", ":", "("]
    let endsOnWord = names.allSatisfy { n in n.count == p.count || seps.contains(Array(n)[p.count]) }
    if !endsOnWord { while let c = p.last, !seps.contains(c) { p.removeLast() } }
    let out = String(p).trimmingCharacters(in: CharacterSet(charactersIn: " -_.:(0123456789"))
    return out.count >= 3 ? out : nil
}

/// Sorts a group into labeled families (2+ look-alikes) and loose items, in A–Z order.
func familySections(_ items: [AppItem]) -> [FamilySection] {
    var famOf: [String: String] = [:]
    var brand = Set<String>()
    for a in items { if let f = knownFamily(a.name) { famOf[a.id] = f } }
    // Brand / product lines: same first word, 2 or more items.
    let rest = items.filter { famOf[$0.id] == nil }
    let byWord = Dictionary(grouping: rest, by: { firstWord($0.name) })
    for (w, list) in byWord where list.count >= 2 && w.count >= 3 {
        let l = displayName(sharedWords(list.map(\.name)) ?? w.capitalized)
        brand.insert(l)
        for a in list { famOf[a.id] = l }
    }
    // Families with just one member are not families.
    let counts = Dictionary(grouping: items.compactMap { famOf[$0.id] }, by: { $0 }).mapValues(\.count)
    for (id, f) in famOf where (counts[f] ?? 0) < 2 { famOf[id] = nil }

    // Units sorted A–Z by family name or own name.
    struct Unit { let key: String; let title: String?; let items: [AppItem] }
    var units: [Unit] = []
    for (f, list) in Dictionary(grouping: items.filter { famOf[$0.id] != nil }, by: { famOf[$0.id]! }) {
        units.append(Unit(key: f, title: f, items: list.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }))
    }
    for a in items where famOf[a.id] == nil { units.append(Unit(key: a.name, title: nil, items: [a])) }
    units.sort { $0.key.localizedStandardCompare($1.key) == .orderedAscending }

    // Glue neighbouring loose items into one plain block.
    var out: [FamilySection] = []
    var loose: [AppItem] = []
    func flush() { if !loose.isEmpty { out.append(FamilySection(id: "loose-\(out.count)", title: nil, items: loose)); loose = [] } }
    for u in units {
        if let t = u.title { flush(); out.append(FamilySection(id: "fam-\(t)", title: t, items: u.items, strip: brand.contains(t) ? t : nil)) }
        else { loose += u.items }
    }
    flush()
    return out
}

/// Easier-to-read names: SHOUTING WORDS become Normal Words (all-caps is harder to read),
/// model numbers like TB-303 or DX7 stay as they are.
func displayName(_ s: String) -> String {
    s.split(separator: " ", omittingEmptySubsequences: false).map { w -> String in
        let word = String(w)
        let letters = word.filter(\.isLetter)
        if letters.count >= 4, letters == letters.uppercased(), !word.contains(where: \.isNumber) {
            return word.prefix(1) + word.dropFirst().lowercased()
        }
        return word
    }.joined(separator: " ")
}
