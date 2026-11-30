// Generates the tvOS app icon (frosted photo cards over a blue/magenta glow) as a layered image stack.
// Run from the repository root:  swift tvos/tools/make-icon.swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let catalog = "tvos/ImageViewerPro/Assets.xcassets"
let brand = "\(catalog)/App Icon & Top Shelf Image.brandassets"
let info = ["author": "xcode", "version": 1] as [String: Any]
let rgb = CGColorSpaceCreateDeviceRGB()

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: rgb, components: [CGFloat((hex >> 16) & 255) / 255, CGFloat((hex >> 8) & 255) / 255, CGFloat(hex & 255) / 255, alpha])!
}

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func gradient(_ stops: [(CGFloat, UInt32)]) -> CGGradient {
    CGGradient(colorsSpace: rgb, colors: stops.map { color($0.1) } as CFArray, locations: stops.map { $0.0 })!
}

// Everything is drawn in a 1280x768 design space (origin bottom-left) and scaled to the requested size.
enum Layer { case back, middle, front }

func radial(_ ctx: CGContext, _ hex: UInt32, _ alpha: CGFloat, at center: CGPoint, radius: CGFloat) {
    let g = CGGradient(colorsSpace: rgb, colors: [color(hex, alpha), color(hex, 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
}

func draw(_ layer: Layer, in ctx: CGContext) {
    let cx: CGFloat = 640, cy: CGFloat = 384
    let card = CGRect(x: cx - 290, y: cy - 200, width: 580, height: 400)
    switch layer {
    case .back:
        // Deep navy with the blue, magenta and cyan glows of the app background.
        ctx.drawLinearGradient(gradient([(0, 0x0A0722), (1, 0x120A3A)]), start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 768), options: [])
        radial(ctx, 0x3F68FF, 0.95, at: CGPoint(x: 360, y: 520), radius: 560)
        radial(ctx, 0xBA36FF, 0.9, at: CGPoint(x: 960, y: 260), radius: 560)
        radial(ctx, 0x29C8FF, 0.6, at: CGPoint(x: 620, y: 40), radius: 380)
    case .middle:
        // Two frosted photo cards: one tilted behind, one square on top.
        func glassCard(_ rect: CGRect, fill: (CGFloat, CGFloat), rim: CGFloat) {
            let path = roundedRect(rect, 64)
            ctx.saveGState(); ctx.addPath(path); ctx.clip()
            ctx.drawLinearGradient(CGGradient(colorsSpace: rgb, colors: [color(0xFFFFFF, fill.0), color(0xFFFFFF, fill.1)] as CFArray, locations: [0, 1])!,
                                   start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [])
            ctx.restoreGState()
            ctx.setStrokeColor(color(0xFFFFFF, rim)); ctx.setLineWidth(5)
            ctx.addPath(roundedRect(rect.insetBy(dx: 2.5, dy: 2.5), 62)); ctx.strokePath()
        }
        ctx.saveGState()
        ctx.translateBy(x: cx + 40, y: cy + 30); ctx.rotate(by: 0.14); ctx.translateBy(x: -(cx + 40), y: -(cy + 30))
        glassCard(card.offsetBy(dx: 40, dy: 30), fill: (0.2, 0.05), rim: 0.35)
        ctx.restoreGState()
        // Cut the back card out under the front one so its rim doesn't show through the glass.
        ctx.saveGState(); ctx.setBlendMode(.clear); ctx.addPath(roundedRect(card, 64)); ctx.fillPath(); ctx.restoreGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 50, color: color(0x060320, 0.55))
        glassCard(card, fill: (0.38, 0.1), rim: 0.7)
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
    case .front:
        // Photo glyph on the card: a glowing sun and two mountains.
        let inner = card.insetBy(dx: 70, dy: 60)
        let sun = CGPoint(x: inner.maxX - 90, y: inner.maxY - 70)
        radial(ctx, 0xFFFFFF, 0.55, at: sun, radius: 110)
        ctx.setFillColor(color(0xFFFFFF)); ctx.fillEllipse(in: CGRect(x: sun.x - 42, y: sun.y - 42, width: 84, height: 84))
        let base = inner.minY + 10
        let mountains = CGMutablePath()
        mountains.move(to: CGPoint(x: inner.minX, y: base))
        mountains.addLine(to: CGPoint(x: inner.minX + 150, y: inner.minY + 190))
        mountains.addLine(to: CGPoint(x: inner.minX + 230, y: inner.minY + 110))
        mountains.addLine(to: CGPoint(x: inner.minX + 300, y: inner.minY + 170))
        mountains.addLine(to: CGPoint(x: inner.maxX, y: base))
        mountains.closeSubpath()
        ctx.saveGState(); ctx.addPath(mountains); ctx.clip()
        ctx.drawLinearGradient(CGGradient(colorsSpace: rgb, colors: [color(0xFFFFFF), color(0xDCD4FF, 0.85)] as CFArray, locations: [0, 1])!,
                               start: CGPoint(x: 0, y: inner.minY + 190), end: CGPoint(x: 0, y: base), options: [])
        ctx.restoreGState()
    }
}

func render(_ layer: Layer, width: Int, height: Int, to url: URL) throws {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: CGFloat(width) / 1280, y: CGFloat(height) / 768)
    draw(layer, in: ctx)
    let image = ctx.makeImage()!
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
}

func writeJSON(_ object: Any, to path: String) throws {
    try FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
    try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: path))
}

try? FileManager.default.removeItem(atPath: catalog)
try writeJSON(["info": info], to: "\(catalog)/Contents.json")

let stacks: [(name: String, width: Int, height: Int)] = [("App Icon - Large", 1280, 768), ("App Icon - Small", 400, 240)]
try writeJSON([
    "assets": stacks.map { ["filename": "\($0.name).imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "\($0.width)x\($0.height)"] },
    "info": info,
] as [String: Any], to: "\(brand)/Contents.json")

for stack in stacks {
    let root = "\(brand)/\(stack.name).imagestack"
    let layers: [(String, Layer)] = [("Front", .front), ("Middle", .middle), ("Back", .back)]
    try writeJSON(["layers": layers.map { ["filename": "\($0.0).imagestacklayer"] }, "info": info] as [String: Any], to: "\(root)/Contents.json")
    for (name, layer) in layers {
        let layerRoot = "\(root)/\(name).imagestacklayer"
        try writeJSON(["info": info], to: "\(layerRoot)/Contents.json")
        let set = "\(layerRoot)/Content.imageset"
        try writeJSON(["images": [
            ["idiom": "tv", "filename": "\(name.lowercased()).png", "scale": "1x"],
            ["idiom": "tv", "filename": "\(name.lowercased())@2x.png", "scale": "2x"],
        ], "info": info] as [String: Any], to: "\(set)/Contents.json")
        try render(layer, width: stack.width, height: stack.height, to: URL(fileURLWithPath: "\(set)/\(name.lowercased()).png"))
        try render(layer, width: stack.width * 2, height: stack.height * 2, to: URL(fileURLWithPath: "\(set)/\(name.lowercased())@2x.png"))
    }
}
// Flat logo (all layers composited) used inside the app, e.g. on the source chooser.
let logoSet = "\(catalog)/AppLogo.imageset"
try writeJSON(["images": [["idiom": "universal", "filename": "logo.png", "scale": "1x"], ["idiom": "universal", "filename": "logo@2x.png", "scale": "2x"]], "info": info] as [String: Any], to: "\(logoSet)/Contents.json")
for (name, scaleFactor) in [("logo", 1), ("logo@2x", 2)] {
    let w = 1280 * scaleFactor / 2, h = 768 * scaleFactor / 2
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: CGFloat(w) / 1280, y: CGFloat(h) / 768)
    // Each layer is flattened on its own first, as tvOS does, so the middle layer's cut-out stays local to it.
    for layer in [Layer.back, .middle, .front] {
        let layerCtx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        layerCtx.scaleBy(x: CGFloat(w) / 1280, y: CGFloat(h) / 768)
        draw(layer, in: layerCtx)
        ctx.draw(layerCtx.makeImage()!, in: CGRect(x: 0, y: 0, width: 1280, height: 768))
    }
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(logoSet)/\(name).png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
}
print("Icon written to \(catalog)")
