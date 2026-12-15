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
        let ring = NSBezierPath()
        for start:CGFloat in [77,257] {
            let arc = NSBezierPath()
            arc.appendArc(withCenter:c,radius:6,startAngle:start,endAngle:start+134)
            ring.append(arc)
        }
        ring.lineWidth = 1.5; ring.lineCapStyle = .round
        NSColor.black.setStroke(); ring.stroke()
        let a:CGFloat = .pi * 0.3
        func pt(_ along: CGFloat, _ across: CGFloat) -> NSPoint {
            NSPoint(x: c.x + cos(a) * along - sin(a) * across, y: c.y + sin(a) * along + cos(a) * across)
        }
        let needle = NSBezierPath()
        needle.move(to:pt(7.7,0)); needle.line(to:pt(0,2.2))
        needle.line(to:pt(-7,0)); needle.line(to:pt(0,-2.2)); needle.close()
        needle.appendOval(in:NSRect(x:7.2,y:7.2,width:1.6,height:1.6))
        needle.windingRule = .evenOdd
        NSColor.black.setFill(); needle.fill()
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
