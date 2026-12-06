import AppKit
import Foundation
let source = CommandLine.arguments[1], folder = CommandLine.arguments[2]
// macOS artwork approved separately; preserve the Windows seven-frame ICO.
guard let image = NSImage(contentsOfFile: source) else { fatalError("approved macOS icon unreadable") }
try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.current?.imageInterpolation = .high
        let edge = CGFloat(pixels)
        // Clip export fringe to the unchanged white plate; preserve internal artwork.
        let plate = NSBezierPath(roundedRect:NSRect(x:edge * 0.04,y:edge * 0.04,width:edge * 0.92,height:edge * 0.92),xRadius:edge * 0.20,yRadius:edge * 0.20)
        plate.addClip()
        NSColor.white.setFill();plate.fill()
        image.draw(in:NSRect(x:0,y:0,width:edge,height:edge),from:.zero,operation:.sourceOver,fraction:1)
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder + "/icon_\(size)x\(size)\(suffix).png"))
    }
}
