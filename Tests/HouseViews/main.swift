// Render the same rig from the front, both sides and back, running and at first contact.
// Compile with the sources listed in OPERATIONS.md. Supply the output PNG path.
import AppKit
let n = 168, w = 7 * n, h = 10 * 168
let c = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
c.setFillColor(CGColor(red:0.93,green:0.925,blue:0.90,alpha:1)); c.fill(CGRect(x:0,y:0,width:w,height:h))
for (i,s) in ([Style.builtins[0]] + House.styles).enumerated() {
 for (j,angle) in [Float(-1.57),-2.35,-3.14,2.35,1.57,-2.5,-0.72].enumerated() {
  let im=Still.image(s, act: j == 6 ? .leftPaw : (j == 5 ? .run : .idle), t: j == 6 ? 0.12 : Float(j) * 0.21, heading: angle,scale:1.5,crop:CGRect(x:36,y:18,width:n,height:168))!
  c.draw(im,in:CGRect(x:n*j,y:h-168*(i+1),width:n,height:168))
 }
}
Still.png(c.makeImage()!,CommandLine.arguments[1])
