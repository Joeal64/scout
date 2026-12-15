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
        // A trail in the shape of an S, leading to a spot.
        let trail = NSBezierPath()
        trail.move(to:NSPoint(x:329,y:308)); trail.line(to:NSPoint(x:529,y:308))
        trail.appendArc(withCenter:NSPoint(x:529,y:402),radius:94,startAngle:-90,endAngle:90,clockwise:false)
        trail.line(to:NSPoint(x:441,y:496))
        trail.appendArc(withCenter:NSPoint(x:441,y:590),radius:94,startAngle:270,endAngle:90,clockwise:true)
        trail.line(to:NSPoint(x:tiny ? 535 : 549,y:684))
        trail.lineCapStyle = .round; trail.lineWidth = tiny ? 94 : 84
        NSColor.black.setStroke(); trail.stroke()
        func dot(_ r:CGFloat) -> NSBezierPath { NSBezierPath(ovalIn:NSRect(x:663-r,y:684-r,width:r*2,height:r*2)) }
        NSColor.black.setFill(); dot(tiny ? 80 : 74).fill()
        if !tiny { NSColor.white.setFill(); dot(26).fill() }
        return true
    }
    return NSBitmapImageRep(data:image.tiffRepresentation!)!.representation(using:.png,properties:[:])!
}
let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (n, px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
    try! icon(CGFloat(px)).write(to: URL(fileURLWithPath: "\(out)/icon_\(n).png"))
}
