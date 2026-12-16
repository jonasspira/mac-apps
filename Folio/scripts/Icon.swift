import AppKit
let dest = URL(fileURLWithPath: CommandLine.arguments[1])
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:px,pixelsHigh:px,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        let context = NSGraphicsContext.current!.cgContext
        context.scaleBy(x:CGFloat(px)/1024,y:CGFloat(px)/1024)
        func color(_ hex: Int) {
            NSColor(srgbRed:CGFloat(hex >> 16)/255,green:CGFloat(hex >> 8 & 255)/255,
                    blue:CGFloat(hex & 255)/255,alpha:1).setFill()
        }
        color(0x212225)
        NSBezierPath(roundedRect:NSRect(x:86,y:86,width:852,height:852),xRadius:194,yRadius:194).fill()
        let folder = NSBezierPath()
        folder.move(to:CGPoint(x:216,y:323))
        folder.line(to:CGPoint(x:216,y:715))
        folder.curve(to:CGPoint(x:283,y:782),controlPoint1:CGPoint(x:216,y:761),controlPoint2:CGPoint(x:237,y:782))
        folder.line(to:CGPoint(x:449,y:782))
        folder.line(to:CGPoint(x:520,y:691))
        folder.line(to:CGPoint(x:741,y:691))
        folder.curve(to:CGPoint(x:808,y:624),controlPoint1:CGPoint(x:785,y:691),controlPoint2:CGPoint(x:808,y:670))
        folder.line(to:CGPoint(x:808,y:323))
        folder.curve(to:CGPoint(x:741,y:256),controlPoint1:CGPoint(x:808,y:277),controlPoint2:CGPoint(x:785,y:256))
        folder.line(to:CGPoint(x:283,y:256))
        folder.curve(to:CGPoint(x:216,y:323),controlPoint1:CGPoint(x:237,y:256),controlPoint2:CGPoint(x:216,y:277))
        folder.close()
        folder.addClip()
        color(0x357de8); folder.fill()
        color(0xbf63f3); NSRect(x:520,y:200,width:350,height:491).fill()
        func panel(_ hex:Int,_ right:CGFloat) {
            color(hex)
            let path = NSBezierPath()
            path.move(to:CGPoint(x:200,y:554))
            path.line(to:CGPoint(x:right,y:554))
            path.line(to:CGPoint(x:right-195,y:256))
            path.line(to:CGPoint(x:200,y:256))
            path.close();path.fill()
        }
        panel(0xfca700,808);panel(0x82b536,593)
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(points)x\(points)" + (scale == 1 ? "" : "@2x") + ".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:dest.appendingPathComponent(filename))
    }
}
