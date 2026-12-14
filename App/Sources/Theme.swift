import SwiftUI
import AppKit

// One slate blue accent, adjusted for each system appearance.
let teal = Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        ? NSColor(srgbRed: 0.60, green: 0.77, blue: 0.90, alpha: 1)
        : NSColor(srgbRed: 0.17, green: 0.34, blue: 0.48, alpha: 1)
})
let violet = Color.secondary

func drawBar(in rect: NSRect, fraction: CGFloat, text: String, fontSize: CGFloat, done: Bool, failed: Bool, dark: Bool) {
    let radius: CGFloat = 3
    let track = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    (dark ? NSColor.white.withAlphaComponent(0.16) : NSColor.black.withAlphaComponent(0.10)).setFill()
    track.fill()
    let f = max(0, min(1, fraction))
    if f > 0 {
        NSGraphicsContext.saveGraphicsState()
        track.addClip()
        let fillRect = NSRect(x: rect.minX, y: rect.minY, width: rect.width * f, height: rect.height)
        let fill = NSBezierPath(roundedRect: fillRect, xRadius: radius, yRadius: radius)
        (failed ? NSColor.systemRed : NSColor(srgbRed: 0.20, green: 0.36, blue: 0.49, alpha: 1)).setFill()
        fill.fill()
        NSGraphicsContext.restoreGraphicsState()
    }
    let color: NSColor = (f > 0.45 || dark) ? .white : .labelColor
    let s = NSAttributedString(string: text, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .bold), .foregroundColor: color])
    let sz = s.size()
    let shadow = NSShadow(); shadow.shadowColor = NSColor.black.withAlphaComponent(0.35); shadow.shadowBlurRadius = 2
    NSGraphicsContext.saveGraphicsState(); shadow.set()
    s.draw(at: NSPoint(x: rect.midX - sz.width / 2, y: rect.midY - sz.height / 2))
    NSGraphicsContext.restoreGraphicsState()
}

func menuBarImage(_ s: LiveState, failed: Bool, dark: Bool) -> NSImage {
    NSImage(size: NSSize(width: 62, height: 16), flipped: false) { r in
        let rect = r.insetBy(dx: 0.5, dy: 1)
        switch true {
        case s.phase == "idle": drawBar(in: rect, fraction: 0, text: "☀︎", fontSize: 10, done: false, failed: false, dark: dark)
        case s.isDone: drawBar(in: rect, fraction: 1, text: failed ? "!" : "✓", fontSize: 11, done: true, failed: failed, dark: dark)
        default: drawBar(in: rect, fraction: CGFloat(s.percent) / 100, text: s.isReview ? "Review" : "\(s.percent)%",
                         fontSize: 10, done: false, failed: failed, dark: dark)
        }
        return true
    }
}

/// SwiftUI version of the bar for windows.
struct BarView: View {
    let fraction: Double; let label: String; var done = false; var failed = false
    var body: some View {
        HStack {
            ProgressView(value: min(1, max(0, fraction))).tint(failed ? Color.red : teal)
            Text(label).font(.callout).monospacedDigit().fixedSize()
        }
    }
}

struct Pill: View {
    let text: String; let color: Color
    var body: some View {
        Text(text).font(.caption).foregroundColor(color)
    }
}

struct Card<Content: View>: View {
    let title: String; let icon: String; @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon).font(.system(size: 13, weight: .bold))
                .foregroundStyle(.primary)
            content
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.035)).clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

/// Page header shared by every page, matching the Today page: large title, subtitle, divider.
/// `icon` is kept for callers but no longer drawn, so all titles line up with the content.
struct Header: View {
    let title: String; let subtitle: String; let icon: String
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 26, weight: .bold))
                    if !subtitle.isEmpty { Text(subtitle).foregroundStyle(.secondary) }
                }
                Spacer()
            }
            .padding(.leading, 24).padding(.trailing, 18).padding(.vertical, 18)
            Divider()
        }
        .accessibilityElement(children: .combine)
    }
}

func daysUntil(_ due: String?) -> Int? {
    guard let d = due?.prefix(10) else { return nil }
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
    guard let date = f.date(from: String(d)) else { return nil }
    return Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: date).day
}

func openURL(_ s: String?) { if let s, let u = URL(string: s), ["http","https"].contains(u.scheme?.lowercased() ?? ""), u.host != nil { NSWorkspace.shared.open(u) } }
