// Draw the Dock mark at each native size. Use wider strokes in the smallest slots.
import AppKit

func icon(_ s:CGFloat) -> Data {
    let image = NSImage(size:NSSize(width:s,height:s),flipped:false) { _ in
        let tiny = s <= 32
        let transform = NSAffineTransform()
        transform.scale(by:s/1024)
        transform.concat()
        let box = NSRect(x:100,y:100,width:824,height:824)
        let tile = NSBezierPath(roundedRect:box,xRadius:188,yRadius:188)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
        shadow.shadowBlurRadius = 21*s/1024
        shadow.shadowOffset = NSSize(width:0,height:-10*s/1024)
        shadow.set()
        NSColor.white.setFill(); tile.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSColor.white.setFill(); tile.fill()
        if !tiny {
            let rim = NSBezierPath(roundedRect:box.insetBy(dx:4,dy:4),xRadius:185,yRadius:185)
            NSColor.black.withAlphaComponent(0.10).setStroke(); rim.lineWidth = 6; rim.stroke()
        }
        let centre = NSPoint(x:512,y:512)
        let bearing:CGFloat = 54
        let gap:CGFloat = tiny ? 23 : 16
        for offset:CGFloat in [0,180] {
            let arc = NSBezierPath()
            arc.appendArc(withCenter:centre,radius:284,startAngle:bearing+offset+gap,endAngle:bearing+offset+180-gap)
            arc.lineCapStyle = .round
            arc.lineWidth = tiny ? 72 : 54
            NSColor.black.setStroke(); arc.stroke()
        }
        let theta = bearing * .pi / 180
        func point(_ a:CGFloat,_ b:CGFloat) -> NSPoint {
            NSPoint(x:512+cos(theta)*a-sin(theta)*b,y:512+sin(theta)*a+cos(theta)*b)
        }
        let width:CGFloat = tiny ? 128 : 110
        let needle = NSBezierPath()
        needle.move(to:point(356,0))
        needle.line(to:point(0,width))
        needle.line(to:point(-324,0))
        needle.line(to:point(0,-width))
        needle.close()
        NSColor.black.setFill(); needle.fill()
        NSColor.black.setStroke(); needle.lineJoinStyle = .round; needle.lineWidth = 9; needle.stroke()
        let radius:CGFloat = tiny ? 53 : 47
        let hub = NSBezierPath(ovalIn:NSRect(x:512-radius,y:512-radius,width:radius*2,height:radius*2))
        NSColor.white.setFill(); hub.fill()
        return true
    }
    return NSBitmapImageRep(data:image.tiffRepresentation!)!.representation(using:.png,properties:[:])!
}
let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (n, px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
    try! icon(CGFloat(px)).write(to: URL(fileURLWithPath: "\(out)/icon_\(n).png"))
}
