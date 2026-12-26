import AppKit

/// Generates AetherNote's clean, modern Apple-native Journal app icon (1024x1024).
let output = CommandLine.arguments[1]
let size = 1024
let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size,
    pixelsHigh: size,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

// macOS squircle outer canvas (deep editorial obsidian-slate gradient)
let outerRect = NSRect(x: 64, y: 64, width: 896, height: 896)
let outer = NSBezierPath(roundedRect: outerRect, xRadius: 204, yRadius: 204)
let bgGradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.08, green: 0.11, blue: 0.18, alpha: 1.0),
    NSColor(calibratedRed: 0.15, green: 0.22, blue: 0.34, alpha: 1.0)
])!
bgGradient.draw(in: outer, angle: 70)

// Crisp subtle top specular rim
NSColor.white.withAlphaComponent(0.16).setStroke()
outer.lineWidth = 4
outer.stroke()

// Clean white editorial journal page floating inside
let pageRect = NSRect(x: 236, y: 186, width: 552, height: 652)
let pagePath = NSBezierPath(roundedRect: pageRect, xRadius: 72, yRadius: 72)
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.32)
shadow.shadowBlurRadius = 42
shadow.shadowOffset = NSSize(width: 0, height: -18)
shadow.set()
NSColor(calibratedRed: 0.99, green: 0.99, blue: 1.0, alpha: 0.97).setFill()
pagePath.fill()
NSShadow().set()

// Subtle left spine tint
let spineRect = NSRect(x: 236, y: 186, width: 54, height: 652)
NSGraphicsContext.saveGraphicsState()
pagePath.addClip()
NSColor(calibratedRed: 0.92, green: 0.94, blue: 0.97, alpha: 1.0).setFill()
NSBezierPath(rect: spineRect).fill()

// Accent bookmark ribbon at top-right of page
let ribbon = NSBezierPath()
ribbon.move(to: NSPoint(x: 640, y: 838))
ribbon.line(to: NSPoint(x: 706, y: 838))
ribbon.line(to: NSPoint(x: 706, y: 696))
ribbon.line(to: NSPoint(x: 673, y: 728))
ribbon.line(to: NSPoint(x: 640, y: 696))
ribbon.close()
NSColor(calibratedRed: 0.22, green: 0.51, blue: 0.98, alpha: 1.0).setFill()
ribbon.fill()
NSGraphicsContext.restoreGraphicsState()

// Crisp typographic lines + active dot inside the page
NSColor(calibratedRed: 0.22, green: 0.51, blue: 0.98, alpha: 1.0).setFill()
NSBezierPath(ovalIn: NSRect(x: 344, y: 652, width: 34, height: 34)).fill()
NSColor(calibratedRed: 0.12, green: 0.15, blue: 0.22, alpha: 0.88).setFill()
NSBezierPath(roundedRect: NSRect(x: 404, y: 656, width: 196, height: 26), xRadius: 13, yRadius: 13).fill()

let rows: [(CGFloat, CGFloat, CGFloat)] = [
    (544, 344, 344),
    (460, 344, 296),
    (376, 344, 326),
    (292, 344, 224)
]
for (y, x, w) in rows {
    NSColor(calibratedRed: 0.14, green: 0.18, blue: 0.26, alpha: 0.18).setFill()
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: 20), xRadius: 10, yRadius: 10).fill()
}

NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
