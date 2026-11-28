// Renders the app icon to a 1024 px PNG. Usage: swift make-icon.swift out.png
import AppKit

let size: CGFloat = 1024
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

// macOS icon grid: 824 px body centered, with a soft drop shadow.
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let radius: CGFloat = 185
let path = NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius)

ctx.saveGState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
shadow.shadowBlurRadius = 28
shadow.shadowOffset = NSSize(width: 0, height: -12)
shadow.set()
NSColor.black.setFill()
path.fill()
ctx.restoreGState()

ctx.saveGState()
path.addClip()
NSGradient(colors: [
    NSColor(srgbRed: 0.49, green: 0.36, blue: 1.00, alpha: 1),
    NSColor(srgbRed: 0.23, green: 0.51, blue: 0.96, alpha: 1),
])!.draw(in: body, angle: -60)
// Top sheen.
NSGradient(colors: [NSColor.white.withAlphaComponent(0.22), NSColor.white.withAlphaComponent(0)])!
    .draw(in: NSRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
ctx.restoreGState()

// Waveform bars.
let heights: [CGFloat] = [0.22, 0.42, 0.68, 0.92, 0.68, 0.42, 0.22]
let barW: CGFloat = 58, gap: CGFloat = 40
let total = CGFloat(heights.count) * barW + CGFloat(heights.count - 1) * gap
var x = body.midX - total / 2
NSColor.white.setFill()
for h in heights {
    let barH = 520 * h
    let r = NSRect(x: x, y: body.midY - barH / 2, width: barW, height: barH)
    NSBezierPath(roundedRect: r, xRadius: barW / 2, yRadius: barW / 2).fill()
    x += barW + gap
}
img.unlockFocus()

let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
