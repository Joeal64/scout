// Renders a 1920x1080 title card for the promo video: compass icon, a headline and a subline.
// Usage: make_card <icon.png|-> "<headline>" "<subline>" <out.png>
import AppKit
let a = CommandLine.arguments
let W: CGFloat = 1920, H: CGFloat = 1080
let img = NSImage(size: NSSize(width: W, height: H), flipped: false) { r in
    NSGradient(starting: NSColor(calibratedRed: 0.13, green: 0.21, blue: 0.29, alpha: 1),
               ending: NSColor(calibratedRed: 0.07, green: 0.11, blue: 0.15, alpha: 1))?.draw(in: r, angle: -90)
    var y = H / 2 - 40
    if a[1] != "-", let icon = NSImage(contentsOfFile: a[1]) {
        icon.draw(in: NSRect(x: W / 2 - 130, y: H / 2 + 40, width: 260, height: 260)); y = H / 2 - 110
    }
    let ivory = NSColor(calibratedRed: 0.96, green: 0.95, blue: 0.92, alpha: 1)
    let orange = NSColor(calibratedRed: 0.91, green: 0.47, blue: 0.26, alpha: 1)
    func center(_ s: String, _ font: NSFont, _ color: NSColor, _ y: CGFloat) {
        let at = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color])
        at.draw(at: NSPoint(x: (W - at.size().width) / 2, y: y))
    }
    center(a[2], .systemFont(ofSize: 84, weight: .bold), ivory, y)
    center(a[3], .systemFont(ofSize: 40, weight: .regular), orange, y - 80)
    return true
}
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[4]))
