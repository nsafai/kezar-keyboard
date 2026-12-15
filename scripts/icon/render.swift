import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
let fontURL = URL(fileURLWithPath: args[1]) as CFURL
let out = URL(fileURLWithPath: args[2]) as CFURL
let size = 1024
let u = CGFloat(size) / 100
func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.translateBy(x: 0, y: CGFloat(size)); ctx.scaleBy(x: 1, y: -1)
ctx.setFillColor(c(0x4a6a8b)); ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
func rr(_ y: CGFloat) -> CGPath { CGPath(roundedRect: CGRect(x: 22*u, y: y*u, width: 56*u, height: 60*u), cornerWidth: 12*u, cornerHeight: 12*u, transform: nil) }
ctx.setFillColor(c(0x000000, 0.28)); ctx.addPath(rr(21)); ctx.fillPath()
ctx.setFillColor(c(0xffffff)); ctx.addPath(rr(18)); ctx.fillPath()
let desc = (CTFontManagerCreateFontDescriptorsFromURL(fontURL) as! [CTFontDescriptor])[0]
let font = CTFontCreateWithFontDescriptor(desc, 38*u, nil)
print("font:", CTFontCopyFullName(font))
var ch: [UniChar] = Array("K".utf16); var g = [CGGlyph](repeating: 0, count: 1)
CTFontGetGlyphsForCharacters(font, &ch, &g, 1)
let path = CTFontCreatePathForGlyph(font, g[0], nil)!
let box = path.boundingBoxOfPath
var t = CGAffineTransform(translationX: 50*u - box.midX, y: 48*u + box.height/2 - box.maxY).scaledBy(x: 1, y: 1)
ctx.saveGState()
ctx.translateBy(x: 0, y: 48*u * 2); ctx.scaleBy(x: 1, y: -1)
ctx.addPath(path.copy(using: &t)!); ctx.setFillColor(c(0x151210)); ctx.fillPath()
ctx.restoreGState()
let dest = CGImageDestinationCreateWithURL(out, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil); CGImageDestinationFinalize(dest)
