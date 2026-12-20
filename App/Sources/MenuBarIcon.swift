// Menu-bar image: the Scout trail, which adapts to light/dark menu bars,
// with today's progress as text beside it ("64%"), a tick when done, or a red "!" on problems.
import AppKit

func scoutMenuBarImage(_ s: LiveState, failed: Bool, seen: Bool = false) -> NSImage {
    let label: String
    switch true {
    case s.phase == "idle": label = ""
    case s.stats.state == "paused": label = "Ⅱ"
    case s.isDone: label = seen ? "" : failed ? "!" : "✓"
    case s.isReview && s.pace == nil: label = "review"
    default: label = "\(s.percent)%"
    }
    let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
    let textW = label.isEmpty ? 0 : (label as NSString).size(withAttributes: [.font: font]).width + 4
    let size = NSSize(width: 16 + textW, height: 16)
    let img = NSImage(size: size, flipped: false) { _ in
        let trail = NSBezierPath()
        trail.move(to: NSPoint(x: 2.6, y: 2.4)); trail.line(to: NSPoint(x: 8.3, y: 2.4))
        trail.appendArc(withCenter: NSPoint(x: 8.3, y: 5.1), radius: 2.7, startAngle: -90, endAngle: 90, clockwise: false)
        trail.line(to: NSPoint(x: 5.6, y: 7.8))
        trail.appendArc(withCenter: NSPoint(x: 5.6, y: 10.5), radius: 2.7, startAngle: 270, endAngle: 90, clockwise: true)
        trail.line(to: NSPoint(x: 8.6, y: 13.2))
        trail.lineWidth = 2.1; trail.lineCapStyle = .round
        NSColor.black.setStroke(); trail.stroke()
        NSColor.black.setFill(); NSBezierPath(ovalIn: NSRect(x: 10.3, y: 10.8, width: 4.8, height: 4.8)).fill()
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
