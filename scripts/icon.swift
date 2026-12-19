// Run from the repository root with swift scripts/icon.swift, then use iconutil.
import AppKit

func color(_ rgb: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: 1)
}

func draw(_ size: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(size) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
    let tile = NSBezierPath(roundedRect: NSRect(x: 94, y: 94, width: 836, height: 836),
                            xRadius: 196, yRadius: 196)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.24)
    shadow.shadowBlurRadius = 18 * scale
    shadow.shadowOffset = NSSize(width: 0, height: -12 * scale)
    shadow.set()
    color(0x165689).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [color(0x34ded8),color(0x078fc5),color(0x153273)])!.draw(in:tile,angle:245)
    func point(_ x: CGFloat,_ y: CGFloat) -> NSPoint { NSPoint(x:x,y:y) }
    let sail = NSBezierPath()
    sail.move(to:point(480,801))
    sail.curve(to:point(228,393),controlPoint1:point(430,648),controlPoint2:point(329,499))
    sail.line(to:point(480,427))
    sail.close()
    color(0x9effee).setFill()
    sail.fill()
    let main = NSBezierPath()
    main.move(to:point(522,817))
    main.curve(to:point(772,462),controlPoint1:point(672,748),controlPoint2:point(776,612))
    main.line(to:point(522,432))
    main.close()
    NSColor.white.setFill()
    main.fill()
    color(0x1383b4).setFill()
    NSBezierPath(roundedRect:NSRect(x:566,y:564,width:42,height:106),xRadius:21,yRadius:21).fill()
    let hull = NSBezierPath()
    hull.move(to:point(206,344))
    hull.line(to:point(818,418))
    hull.curve(to:point(206,344),controlPoint1:point(714,176),controlPoint2:point(349,152))
    NSColor.white.setFill()
    hull.fill()
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using:.png,properties:[:])!
}
let folder = URL(fileURLWithPath:".build/MouseSail.iconset", isDirectory:true)
try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
for size in [16,32,128,256,512] {
    for factor in 1...2 {
        let name = "icon_\(size)x\(size)" + (factor == 1 ? "" : "@2x") + ".png"
        try draw(size * factor).write(to:folder.appendingPathComponent(name))
    }
}
try draw(192).write(to:URL(fileURLWithPath:"docs/icon.png"))
