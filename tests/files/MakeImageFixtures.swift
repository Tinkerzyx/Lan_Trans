import Foundation
import CoreGraphics
import ImageIO
let root=URL(fileURLWithPath:CommandLine.arguments[1])
try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
let context=CGContext(data:nil,width:96,height:64,bitsPerComponent:8,bytesPerRow:96*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
context.setFillColor(CGColor(red:0.12,green:0.48,blue:0.9,alpha:1));context.fill(CGRect(x:0,y:0,width:96,height:64))
context.setFillColor(CGColor(red:1,green:0.75,blue:0.15,alpha:1));context.fill(CGRect(x:18,y:14,width:60,height:36))
let image=context.makeImage()!
for (suffix,type) in [("png","public.png"),("jpg","public.jpeg"),("gif","com.compuserve.gif"),("bmp","com.microsoft.bmp")] {
 let count=suffix=="gif" ? 2 : 1
 let url=root.appendingPathComponent("source."+suffix)
 let destination=CGImageDestinationCreateWithURL(url as CFURL,type as CFString,count,nil)!
 for _ in 0..<count {CGImageDestinationAddImage(destination,image,nil)}
 precondition(CGImageDestinationFinalize(destination))
}
let large=CGContext(data:nil,width:2048,height:1536,bitsPerComponent:8,bytesPerRow:2048*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
let pixels=large.data!.assumingMemoryBound(to:UInt8.self)
var random:UInt32=0x12345678
for index in 0..<(2048*1536){random ^= random << 13;random ^= random >> 17;random ^= random << 5;pixels[index*4]=UInt8(truncatingIfNeeded:random);pixels[index*4+1]=UInt8(truncatingIfNeeded:random>>8);pixels[index*4+2]=UInt8(truncatingIfNeeded:random>>16);pixels[index*4+3]=255}
let largeDest=CGImageDestinationCreateWithURL(root.appendingPathComponent("large.png") as CFURL,"public.png" as CFString,1,nil)!
CGImageDestinationAddImage(largeDest,large.makeImage()!,nil);precondition(CGImageDestinationFinalize(largeDest))
let many=CGImageDestinationCreateWithURL(root.appendingPathComponent("many.gif") as CFURL,"com.compuserve.gif" as CFString,513,nil)!
for _ in 0..<513{CGImageDestinationAddImage(many,image,nil)}
precondition(CGImageDestinationFinalize(many))
