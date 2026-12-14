// Menu-bar image: a small monochrome compass that adapts to light/dark menu bars,
// with today's progress as text beside it ("64%"), a tick when done, or a red "!" on problems.
import AppKit

func scoutMenuBarImage(_ s: LiveState, failed: Bool, seen: Bool = false) -> NSImage {
    let label: String
    switch true {
    case s.phase == "idle": label = ""
    case s.stats.state == "paused": label = "Ⅱ"
    case s.isDone: label = seen ? "" : failed ? "!" : "✓"
    case s.isReview: label = "review"
    default: label = "\(s.percent)%"
    }
    let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
    let textW = label.isEmpty ? 0 : (label as NSString).size(withAttributes: [.font: font]).width + 4
    let size = NSSize(width: 16 + textW, height: 16)
    let img = NSImage(size: size, flipped: false) { _ in
        let c = NSPoint(x: 8, y: 8)
        let ring = NSBezierPath(ovalIn: NSRect(x: 1.5, y: 1.5, width: 13, height: 13)); ring.lineWidth = 1.5
        NSColor.black.setStroke(); ring.stroke()
        // needle pointing north-east: solid half and outline half
        let a: CGFloat = .pi / 4 + .pi / 8
        func pt(_ along: CGFloat, _ across: CGFloat) -> NSPoint {
            NSPoint(x: c.x + cos(a) * along - sin(a) * across, y: c.y + sin(a) * along + cos(a) * across)
        }
        let north = NSBezierPath(); north.move(to: pt(5.2, 0)); north.line(to: pt(0, 1.7)); north.line(to: pt(0, -1.7)); north.close()
        NSColor.black.setFill(); north.fill()
        let south = NSBezierPath(); south.move(to: pt(-5.2, 0)); south.line(to: pt(0, 1.7)); south.line(to: pt(0, -1.7)); south.close()
        south.lineWidth = 1; NSColor.black.setStroke(); south.stroke()
        if !label.isEmpty {
            let color: NSColor = (failed && s.isDone) ? .systemRed : .black
            (label as NSString).draw(at: NSPoint(x: 19, y: 1), withAttributes: [.font: font, .foregroundColor: color])
        }
        return true
    }
    // Template images take the menu bar's own colour; a red warning needs a normal image.
    img.isTemplate = !(failed && s.isDone)
    return img
}
