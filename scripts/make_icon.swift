// Draws the neo-brutalist app icon and writes AppIcon.icns. Run from ~/Hush: swift scripts/make_icon.swift
import AppKit
import CoreText

CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: "Fonts/SpaceGrotesk.ttf") as CFURL, .process, nil)

func hex(_ h: UInt32) -> NSColor {
    NSColor(red: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
}
let ink = hex(0x111111)

func brutalRect(_ r: NSRect, fill: NSColor?, shadow: CGFloat, line: CGFloat, radius: CGFloat = 0) {
    if shadow > 0 {
        ink.setFill()
        NSBezierPath(roundedRect: r.offsetBy(dx: shadow, dy: -shadow), xRadius: radius, yRadius: radius).fill()
    }
    let p = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
    if let fill { fill.setFill(); p.fill() }
    ink.setStroke(); p.lineWidth = line; p.stroke()
}

func drawIcon(_ size: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = size / 1024
    let small = size <= 64   // drop fine detail at tiny sizes so it stays legible

    // Base tile: violet (the app's header colour), thick ink border, hard shadow
    let base = NSRect(x: 92 * s, y: 118 * s, width: 812 * s, height: 812 * s)
    brutalRect(base, fill: hex(0xB99CFF), shadow: 26 * s, line: 30 * s, radius: 150 * s)

    // Noise-cancelling "ripples": square outlines radiating from the badge
    let c = NSPoint(x: base.midX - 8 * s, y: base.midY + 14 * s)
    if !small {
        for (side, w) in [(660.0, 14.0), (540.0, 18.0)] {
            let r = NSRect(x: c.x - side * s / 2, y: c.y - side * s / 2, width: side * s, height: side * s)
            let p = NSBezierPath(rect: r)
            ink.withAlphaComponent(side > 600 ? 0.35 : 0.6).setStroke()
            p.lineWidth = w * s
            p.setLineDash([46 * s, 26 * s], count: 2, phase: 0)
            p.stroke()
        }
    }

    // Yellow badge with the earbuds glyph
    let bs = 400 * s
    let badge = NSRect(x: c.x - bs / 2, y: c.y - bs / 2, width: bs, height: bs)
    brutalRect(badge, fill: hex(0xFFD23F), shadow: 24 * s, line: 24 * s)
    let cfg = NSImage.SymbolConfiguration(pointSize: 230 * s, weight: .bold)
        .applying(NSImage.SymbolConfiguration(paletteColors: [ink]))
    if let glyph = NSImage(systemSymbolName: "earbuds", accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
        let g = glyph.size
        glyph.draw(in: NSRect(x: badge.midX - g.width / 2, y: badge.midY - g.height / 2, width: g.width, height: g.height))
    }

    // Tilted green "HUSH" sticker, bottom right
    if !small {
        NSGraphicsContext.current?.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: 690 * s, yBy: 250 * s); t.rotate(byDegrees: 9)
        t.concat()
        let font = NSFontManager.shared.convert(
            NSFont(name: "Space Grotesk", size: 92 * s) ?? .systemFont(ofSize: 92 * s, weight: .black), toHaveTrait: .boldFontMask)
        let str = NSAttributedString(string: "HUSH", attributes: [.font: font, .foregroundColor: ink, .kern: 2 * s])
        let sz = str.size()
        let r = NSRect(x: -sz.width / 2 - 26 * s, y: -sz.height / 2 - 6 * s, width: sz.width + 52 * s, height: sz.height + 12 * s)
        brutalRect(r, fill: hex(0x5EE6A0), shadow: 14 * s, line: 16 * s)
        str.draw(at: NSPoint(x: -sz.width / 2, y: -sz.height / 2 + 2 * s))
        NSGraphicsContext.current?.restoreGraphicsState()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let fm = FileManager.default
let iconset = "AppIcon.iconset"
try? fm.removeItem(atPath: iconset)
try! fm.createDirectory(atPath: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try! drawIcon(CGFloat(base * scale)).representation(using: .png, properties: [:])!
            .write(to: URL(fileURLWithPath: "\(iconset)/\(name)"))
    }
}
try! drawIcon(1024).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "icon-preview.png"))
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset, "-o", "AppIcon.icns"]
try! task.run(); task.waitUntilExit()
try? fm.removeItem(atPath: iconset)
print("Wrote AppIcon.icns")
