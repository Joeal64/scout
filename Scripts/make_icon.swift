// Draws the Dawnroles icon: a dark gradient squircle, a gradient progress ring and a rising sun.
// Usage: swiftc Scripts/make_icon.swift -o build/make_icon && build/make_icon <out.iconset>
import AppKit
let teal = NSColor(calibratedRed: 0.20, green: 0.85, blue: 0.80, alpha: 1)
let violet = NSColor(calibratedRed: 0.62, green: 0.48, blue: 1.0, alpha: 1)
let gold = NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.35, alpha: 1)
func icon(_ s: CGFloat) -> Data {
    let img = NSImage(size: NSSize(width: s, height: s), flipped: false) { r in
        let sq = NSBezierPath(roundedRect: r.insetBy(dx: s * 0.06, dy: s * 0.06), xRadius: s * 0.22, yRadius: s * 0.22)
        NSGradient(colors: [NSColor(calibratedRed: 0.10, green: 0.12, blue: 0.22, alpha: 1),
                            NSColor(calibratedRed: 0.20, green: 0.15, blue: 0.40, alpha: 1)])?.draw(in: sq, angle: -60)
        let c = NSPoint(x: r.midX, y: r.midY), rad = s * 0.29, w = s * 0.07
        let track = NSBezierPath(); track.appendArc(withCenter: c, radius: rad, startAngle: 0, endAngle: 360)
        track.lineWidth = w; NSColor.white.withAlphaComponent(0.12).setStroke(); track.stroke()
        if let cg = NSGraphicsContext.current?.cgContext {
            let arc = NSBezierPath(); arc.appendArc(withCenter: c, radius: rad, startAngle: 90, endAngle: -180, clockwise: true)
            cg.saveGState(); cg.setLineWidth(w); cg.setLineCap(.round); cg.addPath(arc.cgPath); cg.replacePathWithStrokedPath(); cg.clip()
            NSGradient(starting: teal, ending: violet)?.draw(in: r, angle: -45); cg.restoreGState()
            // sun: half disc sitting on a horizon line, with rays
            let k = s / 256, horizonY = c.y - 10 * k
            cg.saveGState(); cg.clip(to: NSRect(x: 0, y: horizonY, width: s, height: s))
            NSGradient(starting: gold, ending: NSColor(calibratedRed: 1.0, green: 0.55, blue: 0.45, alpha: 1))?
                .draw(in: NSBezierPath(ovalIn: NSRect(x: c.x - 34 * k, y: horizonY - 34 * k, width: 68 * k, height: 68 * k)), angle: 90)
            cg.restoreGState()
            gold.setStroke()
            for a in stride(from: 20.0, through: 160.0, by: 35.0) {
                let rr = a * .pi / 180, p = NSBezierPath()
                p.move(to: NSPoint(x: c.x + cos(rr) * 44 * k, y: horizonY + sin(rr) * 44 * k))
                p.line(to: NSPoint(x: c.x + cos(rr) * 56 * k, y: horizonY + sin(rr) * 56 * k))
                p.lineWidth = 6 * k; p.lineCapStyle = .round; p.stroke()
            }
            let h = NSBezierPath(); h.move(to: NSPoint(x: c.x - 58 * k, y: horizonY)); h.line(to: NSPoint(x: c.x + 58 * k, y: horizonY))
            h.lineWidth = 6 * k; h.lineCapStyle = .round; NSColor.white.withAlphaComponent(0.9).setStroke(); h.stroke()
        }
        return true
    }
    return NSBitmapImageRep(data: img.tiffRepresentation!)!.representation(using: .png, properties: [:])!
}
let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (n, px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
    try! icon(CGFloat(px)).write(to: URL(fileURLWithPath: "\(out)/icon_\(n).png"))
}
