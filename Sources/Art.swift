import AppKit

// Made-up icon art for apps, synths and websites that have no real icon
// (instead of Apple's blank white page). Color comes from the group, so it's easy to spot.

let groupSymbol: [String: String] = [
    "llm": "brain.head.profile", "ai": "sparkles", "player": "dial.medium", "daw": "slider.vertical.3",
    "synth": "pianokeys", "drums": "music.note.list", "samplers": "waveform", "fx": "headphones",
    "tools": "wrench.and.screwdriver", "video": "film", "write": "pencil.and.scribble", "web": "globe",
    "me": "star.fill", "installers": "key.fill", "other": "square.grid.2x2",
]

func initials(_ name: String) -> String {
    let clean = name.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) || $0 == " " || $0 == "-" || $0 == "_" || $0 == "." }
    let words = String(String.UnicodeScalarView(clean))
        .split(whereSeparator: { " -_.".contains($0) }).map(String.init).filter { !$0.isEmpty }
    guard let first = words.first else { return "?" }
    if words.count >= 2 { return (String(first.prefix(1)) + String(words[1].prefix(1))).uppercased() }
    return String(first.prefix(1)).uppercased() + String(first.dropFirst().prefix(1)).lowercased()
}

func artIcon(name: String, groupID: String, hex: UInt32) -> NSImage {
    // Stable little variation per name, so neighbours don't all look identical.
    var h: UInt32 = 2166136261
    for b in name.utf8 { h = (h ^ UInt32(b)) &* 16777619 }
    let base = NSColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        .usingColorSpace(.deviceRGB)!
    var hue = base.hueComponent, sat = base.saturationComponent
    if sat < 0.2 { hue = CGFloat(h % 360) / 360; sat = 0.45 }        // grey groups get a color per app
    hue = (hue + (CGFloat(Int(h % 21) - 10) / 360) + 1).truncatingRemainder(dividingBy: 1)
    let top = NSColor(hue: hue, saturation: max(sat, 0.55), brightness: 0.92, alpha: 1)
    let bottom = NSColor(hue: (hue + 0.06).truncatingRemainder(dividingBy: 1), saturation: min(1, max(sat, 0.55) + 0.2), brightness: 0.48, alpha: 1)

    let size = NSSize(width: 256, height: 256)
    return NSImage(size: size, flipped: false) { _ in
        let r = NSRect(x: 26, y: 26, width: 204, height: 204)
        let shape = NSBezierPath(roundedRect: r, xRadius: 46, yRadius: 46)
        NSGradient(starting: top, ending: bottom)?.draw(in: shape, angle: -60)

        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        // Big faint group symbol in the corner.
        if let sym = NSImage(systemSymbolName: groupSymbol[groupID] ?? "app", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 120, weight: .bold)) {
            let tinted = NSImage(size: sym.size, flipped: false) { rr in
                sym.draw(in: rr); NSColor.white.withAlphaComponent(0.16).set(); rr.fill(using: .sourceAtop); return true
            }
            let s = tinted.size
            tinted.draw(in: NSRect(x: 256 - s.width * 0.85, y: -s.height * 0.12, width: s.width, height: s.height))
        }
        // Soft shine on top.
        NSGradient(starting: NSColor.white.withAlphaComponent(0.28), ending: NSColor.white.withAlphaComponent(0))?
            .draw(in: NSRect(x: 26, y: 128, width: 204, height: 102), angle: -90)
        NSGraphicsContext.restoreGraphicsState()

        // Letters.
        let text = initials(name)
        let font = NSFont.systemFont(ofSize: text.count > 1 ? 92 : 112, weight: .heavy)
        let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: font.pointSize) } ?? font
        let shadow = NSShadow(); shadow.shadowColor = NSColor.black.withAlphaComponent(0.35); shadow.shadowBlurRadius = 8; shadow.shadowOffset = NSSize(width: 0, height: -3)
        let str = NSAttributedString(string: text, attributes: [.font: rounded, .foregroundColor: NSColor.white, .shadow: shadow])
        let ts = str.size()
        str.draw(at: NSPoint(x: 128 - ts.width / 2, y: 128 - ts.height / 2 + 4))
        return true
    }
}

// True when the app bundle ships its own icon (otherwise macOS shows the blank white one).
func bundleHasRealIcon(_ path: String) -> Bool {
    let contents = URL(fileURLWithPath: path).appendingPathComponent("Contents")
    let fm = FileManager.default
    if fm.fileExists(atPath: path + "/Icon\r") { return true }   // custom icon pasted in Finder
    // iPhone/iPad apps on Mac keep their real app inside "Wrapper"; trust macOS for those.
    if fm.fileExists(atPath: URL(fileURLWithPath: path).appendingPathComponent("Wrapper").path) { return true }
    guard let info = NSDictionary(contentsOf: contents.appendingPathComponent("Info.plist")) else { return true }
    let res = contents.appendingPathComponent("Resources")
    if info["CFBundleIconName"] != nil, fm.fileExists(atPath: res.appendingPathComponent("Assets.car").path) { return true }
    if var f = info["CFBundleIconFile"] as? String, !f.isEmpty {
        if !f.hasSuffix(".icns") { f += ".icns" }
        if fm.fileExists(atPath: res.appendingPathComponent(f).path) { return true }
    }
    if let icons = info["CFBundleIcons"] as? [String: Any], !icons.isEmpty { return true }
    return false
}

// Synth plugins: their own icon if the plugin ships one, otherwise made-up art (no blank white page).
import AVFoundation
import UniformTypeIdentifiers
private var synthIconCache: [String: NSImage] = [:]
func synthIcon(_ c: AVAudioUnitComponent) -> NSImage {
    let key = componentKey(c)
    if let i = synthIconCache[key] { return i }
    var img: NSImage?
    if let url = c.componentURL, let r = url.path.range(of: ".app/") {
        // Plugins that live inside an app (AUv3) use the app's icon.
        let app = String(url.path[..<r.lowerBound]) + ".app"
        if bundleHasRealIcon(app) { img = NSWorkspace.shared.icon(forFile: app) }
    }
    if img == nil, let i = c.icon, !looksBlank(i), !looksLikeFolder(i) { img = i }
    let out = img ?? artIcon(name: c.name, groupID: "player", hex: 0x00B4D8)
    synthIconCache[key] = out
    return out
}

/// True for Apple's plain white "document / plugin" pictures (mostly white-grey, no color).
func looksBlank(_ img: NSImage) -> Bool {
    let n = 32
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return false }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    img.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
    NSGraphicsContext.restoreGraphicsState()
    var opaque = 0, pale = 0
    for y in 0..<n { for x in 0..<n {
        guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB), c.alphaComponent > 0.5 else { continue }
        opaque += 1
        if c.saturationComponent < 0.12 && c.brightnessComponent > 0.8 { pale += 1 }
    } }
    return opaque > 0 && Double(pale) / Double(opaque) > 0.7
}

private func pixels(_ img: NSImage, _ n: Int = 16) -> [CGFloat] {
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return [] }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    img.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
    NSGraphicsContext.restoreGraphicsState()
    var out: [CGFloat] = []
    for y in 0..<n { for x in 0..<n { let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) ?? .clear
        out += [c.redComponent * c.alphaComponent, c.greenComponent * c.alphaComponent, c.blueComponent * c.alphaComponent, c.alphaComponent] } }
    return out
}
private let folderPixels = pixels(NSWorkspace.shared.icon(for: .folder))
/// True when a plugin hands back Apple's plain folder picture.
func looksLikeFolder(_ img: NSImage) -> Bool {
    let p = pixels(img)
    guard p.count == folderPixels.count, !p.isEmpty else { return false }
    let diff = zip(p, folderPixels).map { abs($0 - $1) }.reduce(0, +) / CGFloat(p.count)
    return diff < 0.08
}
