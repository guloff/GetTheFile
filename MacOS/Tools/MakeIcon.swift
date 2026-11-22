import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Иконка GetTheFile: тёмная плитка, неоновая орбита и градиентная кнопка со стрелкой загрузки.
// Использование: swift Tools/MakeIcon.swift <out.png>   (1024×1024, сетка иконок macOS)

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png")
let size = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: a)
}

let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.interpolationQuality = .high

// Плитка 824×824 с отступом 100 — стандартная сетка macOS
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: rgb(0x000000, 0.4))
ctx.addPath(tilePath)
ctx.setFillColor(rgb(0x0B0D22))
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(tilePath)
ctx.clip()
let bg = CGGradient(colorsSpace: cs, colors: [rgb(0x1A1650), rgb(0x0B0D22)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 300, y: 924), end: CGPoint(x: 724, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
let glow = CGGradient(colorsSpace: cs, colors: [rgb(0x8B4DFF, 0.55), rgb(0x3D7BFF, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 512), startRadius: 0,
                       endCenter: CGPoint(x: 512, y: 512), endRadius: 430, options: [])

// Неоновая орбита — наклонённый эллипс с градиентной обводкой и свечением
func orbit(rotation: CGFloat, width: CGFloat, alpha: CGFloat) {
    ctx.saveGState()
    ctx.translateBy(x: 512, y: 512)
    ctx.rotate(by: rotation)
    let r = CGRect(x: -330, y: -150, width: 660, height: 300)
    let path = CGPath(roundedRect: r, cornerWidth: 150, cornerHeight: 150, transform: nil)
    ctx.setShadow(offset: .zero, blur: 28, color: rgb(0x8B4DFF, 0.9 * alpha))
    ctx.addPath(path)
    ctx.setLineWidth(width)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let g = CGGradient(colorsSpace: cs, colors: [rgb(0x38E1FF, alpha), rgb(0x3D7BFF, alpha), rgb(0x8B4DFF, alpha), rgb(0xFF4FA3, alpha)] as CFArray,
                       locations: [0, 0.35, 0.7, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: -330, y: 0), end: CGPoint(x: 330, y: 0), options: [])
    ctx.restoreGState()
}
orbit(rotation: 0.38, width: 16, alpha: 1)
orbit(rotation: -0.30, width: 8, alpha: 0.7)

// Красная кнопка
let btn = CGRect(x: 302, y: 362, width: 420, height: 300)
let btnPath = CGPath(roundedRect: btn, cornerWidth: 96, cornerHeight: 96, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 50, color: rgb(0x8B4DFF, 0.8))
ctx.addPath(btnPath)
ctx.setFillColor(rgb(0x5A5CF6))
ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(btnPath)
ctx.clip()
let red = CGGradient(colorsSpace: cs, colors: [rgb(0x4F8BFF), rgb(0x8B4DFF), rgb(0xFF4FA3)] as CFArray, locations: [0, 0.55, 1])!
ctx.drawLinearGradient(red, start: CGPoint(x: 302, y: 662), end: CGPoint(x: 722, y: 362), options: [])
ctx.restoreGState()
ctx.addPath(btnPath)
ctx.setStrokeColor(rgb(0xFFFFFF, 0.35))
ctx.setLineWidth(4)
ctx.strokePath()

// Стрелка загрузки вместо треугольника: стержень + наконечник + полка
ctx.setFillColor(rgb(0xFFFFFF))
ctx.setShadow(offset: .zero, blur: 18, color: rgb(0xFFFFFF, 0.6))
let shaft = CGPath(roundedRect: CGRect(x: 489, y: 500, width: 46, height: 116), cornerWidth: 23, cornerHeight: 23, transform: nil)
ctx.addPath(shaft)
ctx.fillPath()
let head = CGMutablePath()
head.move(to: CGPoint(x: 418, y: 528))
head.addLine(to: CGPoint(x: 606, y: 528))
head.addLine(to: CGPoint(x: 512, y: 434))
head.closeSubpath()
ctx.addPath(head)
ctx.fillPath()
let shelf = CGPath(roundedRect: CGRect(x: 412, y: 398, width: 200, height: 24), cornerWidth: 13, cornerHeight: 13, transform: nil)
ctx.addPath(shelf)
ctx.fillPath()
ctx.restoreGState()

let img = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, img, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("write failed") }
print("✓ \(out.path)")
