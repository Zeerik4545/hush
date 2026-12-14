// Draws the Android adaptive-icon foreground (432px, 108dp at xxxhdpi). Run from ~/Hush:
//   swift scripts/make_android_icon.swift
// The violet background is the colour resource ic_launcher_background.
import AppKit
import CoreText

CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: "Fonts/SpaceGrotesk.ttf") as CFURL, .process, nil)

func hex(_ h: UInt32) -> NSColor {
    NSColor(red: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
}
let ink = hex(0x111111)

func brutalRect(_ r: NSRect, fill: NSColor, shadow: CGFloat, line: CGFloat) {
    ink.setFill(); NSBezierPath(rect: r.offsetBy(dx: shadow, dy: -shadow)).fill()
    fill.setFill(); let p = NSBezierPath(rect: r); p.fill()
    ink.setStroke(); p.lineWidth = line; p.stroke()
}

let size: CGFloat = 432
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let s = size / 108   // px per dp; safe zone is the centre 66dp circle
let c = NSPoint(x: size / 2 - 1 * s, y: size / 2 + 1.5 * s)

for (side, w, a) in [(62.0, 1.3, 0.35), (50.0, 1.7, 0.6)] {
    let r = NSRect(x: c.x - side * s / 2, y: c.y - side * s / 2, width: side * s, height: side * s)
    let p = NSBezierPath(rect: r)
    ink.withAlphaComponent(a).setStroke(); p.lineWidth = w * s
    p.setLineDash([4.2 * s, 2.4 * s], count: 2, phase: 0); p.stroke()
}
let bs = 36 * s
let badge = NSRect(x: c.x - bs / 2, y: c.y - bs / 2, width: bs, height: bs)
brutalRect(badge, fill: hex(0xFFD23F), shadow: 2.2 * s, line: 2.2 * s)
let cfg = NSImage.SymbolConfiguration(pointSize: 21 * s, weight: .bold).applying(NSImage.SymbolConfiguration(paletteColors: [ink]))
if let g = NSImage(systemSymbolName: "earbuds", accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
    g.draw(in: NSRect(x: badge.midX - g.size.width / 2, y: badge.midY - g.size.height / 2, width: g.size.width, height: g.size.height))
}
NSGraphicsContext.current?.saveGraphicsState()
let t = NSAffineTransform(); t.translateX(by: c.x + 17 * s, yBy: c.y - 21 * s); t.rotate(byDegrees: 9); t.concat()
let font = NSFontManager.shared.convert(NSFont(name: "Space Grotesk", size: 8.4 * s) ?? .boldSystemFont(ofSize: 8.4 * s), toHaveTrait: .boldFontMask)
let str = NSAttributedString(string: "HUSH", attributes: [.font: font, .foregroundColor: ink])
let sz = str.size()
brutalRect(NSRect(x: -sz.width / 2 - 2.4 * s, y: -sz.height / 2 - 0.6 * s, width: sz.width + 4.8 * s, height: sz.height + 1.2 * s),
           fill: hex(0x5EE6A0), shadow: 1.3 * s, line: 1.5 * s)
str.draw(at: NSPoint(x: -sz.width / 2, y: -sz.height / 2 + 0.2 * s))
NSGraphicsContext.current?.restoreGraphicsState()
NSGraphicsContext.restoreGraphicsState()

let out = "android/app/src/main/res/drawable-nodpi/ic_launcher_foreground.png"
try? FileManager.default.createDirectory(atPath: "android/app/src/main/res/drawable-nodpi", withIntermediateDirectories: true)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("Wrote \(out)")
