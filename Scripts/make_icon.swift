// Draws the Scout app icon: a compass with an ivory needle and burnt-orange tip on midnight navy.
// Usage: swiftc Scripts/make_icon.swift -o build/make_icon && build/make_icon <out.iconset>
import AppKit

let navyTop = NSColor(calibratedRed: 0.13, green: 0.21, blue: 0.29, alpha: 1)   // lighter navy for depth
let navy = NSColor(calibratedRed: 0x19 / 255.0, green: 0x2A / 255.0, blue: 0x3A / 255.0, alpha: 1)   // #192A3A
let ivory = NSColor(calibratedRed: 0xF5 / 255.0, green: 0xF2 / 255.0, blue: 0xEB / 255.0, alpha: 1)  // #F5F2EB
let orange = NSColor(calibratedRed: 0xE8 / 255.0, green: 0x79 / 255.0, blue: 0x42 / 255.0, alpha: 1) // #E87942

func icon(_ s: CGFloat) -> Data {
    let img = NSImage(size: NSSize(width: s, height: s), flipped: false) { r in
        let k = s / 1024
        // macOS-style squircle with a soft drop shadow
        let body = r.insetBy(dx: 100 * k, dy: 100 * k)
        let sq = NSBezierPath(roundedRect: body, xRadius: 185 * k, yRadius: 185 * k)
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow(); sh.shadowColor = NSColor.black.withAlphaComponent(0.35); sh.shadowBlurRadius = 28 * k; sh.shadowOffset = NSSize(width: 0, height: -12 * k); sh.set()
        navy.setFill(); sq.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: navyTop, ending: navy)?.draw(in: sq, angle: -90)

        let c = NSPoint(x: r.midX, y: r.midY)
        // bezel ring
        let ring = NSBezierPath(ovalIn: NSRect(x: c.x - 300 * k, y: c.y - 300 * k, width: 600 * k, height: 600 * k))
        ring.lineWidth = 22 * k; ivory.withAlphaComponent(0.85).setStroke(); ring.stroke()
        // tick marks: 4 long, 4 short
        for i in 0..<8 {
            let a = CGFloat(i) * .pi / 4, long = i % 2 == 0
            let p = NSBezierPath()
            p.move(to: NSPoint(x: c.x + cos(a) * (long ? 230 : 250) * k, y: c.y + sin(a) * (long ? 230 : 250) * k))
            p.line(to: NSPoint(x: c.x + cos(a) * 272 * k, y: c.y + sin(a) * 272 * k))
            p.lineWidth = (long ? 18 : 10) * k; p.lineCapStyle = .round; ivory.withAlphaComponent(long ? 0.8 : 0.45).setStroke(); p.stroke()
        }
        // needle, tilted to the north-east, with a soft shadow
        let angle: CGFloat = .pi / 4 + .pi / 2 * 0.25
        func pt(_ along: CGFloat, _ across: CGFloat) -> NSPoint {
            NSPoint(x: c.x + cos(angle) * along * k - sin(angle) * across * k, y: c.y + sin(angle) * along * k + cos(angle) * across * k)
        }
        NSGraphicsContext.saveGraphicsState()
        let ns = NSShadow(); ns.shadowColor = NSColor.black.withAlphaComponent(0.4); ns.shadowBlurRadius = 18 * k; ns.shadowOffset = NSSize(width: 0, height: -8 * k); ns.set()
        let north = NSBezierPath(); north.move(to: pt(215, 0)); north.line(to: pt(0, 46)); north.line(to: pt(0, -46)); north.close()
        orange.setFill(); north.fill()
        let south = NSBezierPath(); south.move(to: pt(-215, 0)); south.line(to: pt(0, 46)); south.line(to: pt(0, -46)); south.close()
        ivory.setFill(); south.fill()
        NSGraphicsContext.restoreGraphicsState()
        // subtle shading on one half of each needle for material depth
        let shadeN = NSBezierPath(); shadeN.move(to: pt(215, 0)); shadeN.line(to: pt(0, -46)); shadeN.line(to: pt(0, 0)); shadeN.close()
        NSColor.black.withAlphaComponent(0.14).setFill(); shadeN.fill()
        let shadeS = NSBezierPath(); shadeS.move(to: pt(-215, 0)); shadeS.line(to: pt(0, -46)); shadeS.line(to: pt(0, 0)); shadeS.close()
        NSColor.black.withAlphaComponent(0.10).setFill(); shadeS.fill()
        // hub
        let hub = NSBezierPath(ovalIn: NSRect(x: c.x - 30 * k, y: c.y - 30 * k, width: 60 * k, height: 60 * k))
        navy.setFill(); hub.fill(); hub.lineWidth = 10 * k; ivory.setStroke(); hub.stroke()
        return true
    }
    return NSBitmapImageRep(data: img.tiffRepresentation!)!.representation(using: .png, properties: [:])!
}

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (n, px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
    try! icon(CGFloat(px)).write(to: URL(fileURLWithPath: "\(out)/icon_\(n).png"))
}
