import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
let sources = ["HealthSet-stable-heart-1024.png","HealthSet-stable-heart-dark-1024.png"]
let outputs = ["adaptive-light.png","adaptive-dark.png"]
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
for (source,output) in zip(sources,outputs) {
 let url = URL(fileURLWithPath:source)
 let src = CGImageSourceCreateWithURL(url as CFURL,nil)!
 let image = CGImageSourceCreateImageAtIndex(src,0,nil)!
 let c = CGContext(data:nil,width:1024,height:1024,bitsPerComponent:8,bytesPerRow:4096,space:colorSpace,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
 c.clear(CGRect(x:0,y:0,width:1024,height:1024))
 c.interpolationQuality = .high
 c.draw(image,in:CGRect(x:102,y:102,width:820,height:820))
 let dest=CGImageDestinationCreateWithURL(URL(fileURLWithPath:output) as CFURL,UTType.png.identifier as CFString,1,nil)!
 CGImageDestinationAddImage(dest,c.makeImage()!,nil)
 precondition(CGImageDestinationFinalize(dest))
 let pixel = CGContext(data:nil,width:1,height:1,bitsPerComponent:8,bytesPerRow:4,space:colorSpace,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
 pixel.draw(image,in:CGRect(x:0,y:0,width:1024,height:1024))
 let ptr=pixel.data!.assumingMemoryBound(to:UInt8.self)
 print(source,String(format:"#%02X%02X%02X",ptr[0],ptr[1],ptr[2]))
}
