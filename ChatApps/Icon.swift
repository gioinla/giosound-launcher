import AppKit
// usage: Icon <out.png> <hex color> <letter>
let a = CommandLine.arguments
let hex = UInt32(a[2], radix: 16)!
let col = NSColor(red: CGFloat((hex >> 16) & 255)/255, green: CGFloat((hex >> 8) & 255)/255, blue: CGFloat(hex & 255)/255, alpha: 1)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185).fill(with: col)
let s = NSAttributedString(string: a[3], attributes: [.font: NSFont.systemFont(ofSize: 520, weight: .heavy), .foregroundColor: NSColor.white])
let sz = s.size()
s.draw(at: NSPoint(x: 512 - sz.width/2, y: 512 - sz.height/2))
NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1]))
extension NSBezierPath { func fill(with c: NSColor) { c.setFill(); fill() } }
