import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = root.appendingPathComponent("Resources/AppIcon.iconset", isDirectory: true)
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let baseSize: CGFloat = 1024
let image = NSImage(size: NSSize(width: baseSize, height: baseSize))
image.lockFocus()

let full = NSRect(x: 0, y: 0, width: baseSize, height: baseSize)
NSColor.clear.setFill()
full.fill()

let tile = full.insetBy(dx: 64, dy: 64)
let tilePath = NSBezierPath(roundedRect: tile, xRadius: 220, yRadius: 220)
let tileGradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.10, green: 0.10, blue: 0.12, alpha: 1),
    NSColor(calibratedRed: 0.18, green: 0.18, blue: 0.21, alpha: 1)
])!
tileGradient.draw(in: tilePath, angle: -90)

NSColor.white.withAlphaComponent(0.08).setStroke()
tilePath.lineWidth = 3
tilePath.stroke()

let pad = full.insetBy(dx: 220, dy: 250)
let padPath = NSBezierPath(roundedRect: pad, xRadius: 120, yRadius: 120)
NSColor(calibratedRed: 0.06, green: 0.06, blue: 0.08, alpha: 1).setFill()
padPath.fill()
NSColor.white.withAlphaComponent(0.16).setStroke()
padPath.lineWidth = 4
padPath.stroke()

func rail(x: CGFloat, color: NSColor) {
    let rect = NSRect(x: x, y: 322, width: 30, height: 380)
    let path = NSBezierPath(roundedRect: rect, xRadius: 15, yRadius: 15)
    let gradient = NSGradient(colors: [
        color.withAlphaComponent(1),
        color.withAlphaComponent(0.35)
    ])!
    gradient.draw(in: path, angle: -90)
}

rail(x: 274, color: NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.10, alpha: 1))
rail(x: 720, color: NSColor(calibratedRed: 0.10, green: 0.55, blue: 1.0, alpha: 1))

let dot = NSBezierPath(ovalIn: NSRect(x: 262, y: 460, width: 54, height: 54))
NSColor.white.withAlphaComponent(0.92).setFill()
dot.fill()

image.unlockFocus()

let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, pixels) in sizes {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        fatalError("Could not create bitmap for \(name)")
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()

    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Could not encode \(name)")
    }
    try data.write(to: iconset.appendingPathComponent(name))
}

print("Wrote \(iconset.path)")
