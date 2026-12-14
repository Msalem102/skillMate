// Compile the original Figma mark into each platform's launcher icon slots.
import AppKit
import ImageIO
import UniformTypeIdentifiers

let mark = NSImage(contentsOfFile:"assets/figma/1_161_SkillmateSymbol1.png")!
func icon(_ path:String,_ px:Int,_ fraction:Double = 0.72) throws {
    let ctx = CGContext(data:nil,width:px,height:px,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(CGColor(gray:1,alpha:1))
    ctx.fill(CGRect(x:0,y:0,width:px,height:px))
    ctx.interpolationQuality = .high
    let w = Double(px) * fraction
    let h = w * Double(mark.size.height / mark.size.width)
    ctx.draw(mark.cgImage(forProposedRect:nil,context:nil,hints:nil)!,in:CGRect(x:(Double(px)-w)/2,y:(Double(px)-h)/2,width:w,height:h))
    let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath:path) as CFURL,UTType.png.identifier as CFString,1,nil)!
    CGImageDestinationAddImage(out,ctx.makeImage()!,nil)
    precondition(CGImageDestinationFinalize(out))
}
let dir = "ios/Runner/Assets.xcassets/"
let catalog = dir + "AppIcon.appiconset/"
let info = try JSONSerialization.jsonObject(with:Data(contentsOf:URL(fileURLWithPath:catalog+"Contents.json"))) as! [String:Any]
for item in info["images"] as! [[String:String]] {
    let px = Double(item["size"]!.split(separator:"x")[0])! * Double(item["scale"]!.dropLast())!
    try icon(catalog+item["filename"]!, Int(px))
}
for (suffix,scale) in [("",1),("@2x",2),("@3x",3)]{
    try icon(dir+"LaunchImage.imageset/LaunchImage"+suffix+".png",scale*136)
}
for (density,px) in [("mdpi",48),("hdpi",72),("xhdpi",96),("xxhdpi",144),("xxxhdpi",192)]{
    try icon("android/app/src/main/res/mipmap-"+density+"/ic_launcher.png",px)
}
for px in [192,512]{
    try icon("web/icons/Icon-\(px).png",px)
    try icon("web/icons/Icon-maskable-\(px).png",px,0.62)
}
try icon("web/favicon.png",48)

