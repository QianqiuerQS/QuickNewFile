import AppKit
import CoreGraphics
import Foundation

/// Builds a continuous-curvature macOS squircle path inside `rect`.
func squirclePath(in rect: CGRect, cornerRatio: CGFloat = 0.2237) -> CGPath {
    // Approximate Apple's continuous squircle using cubic Bezier superellipse control offsets.
    let w = rect.width
    let h = rect.height
    let r = min(w, h) * cornerRatio
    let c = r * 1.28195 // Continuous corner handle extension
    let k = r * 0.452   // Smooth tangent pull

    let minX = rect.minX
    let maxX = rect.maxX
    let minY = rect.minY
    let maxY = rect.maxY

    let p = CGMutablePath()
    p.move(to: CGPoint(x: minX + c, y: minY))
    p.addLine(to: CGPoint(x: maxX - c, y: minY))
    p.addCurve(to: CGPoint(x: maxX, y: minY + c),
               control1: CGPoint(x: maxX - k, y: minY),
               control2: CGPoint(x: maxX, y: minY + k))
    p.addLine(to: CGPoint(x: maxX, y: maxY - c))
    p.addCurve(to: CGPoint(x: maxX - c, y: maxY),
               control1: CGPoint(x: maxX, y: maxY - k),
               control2: CGPoint(x: maxX - k, y: maxY))
    p.addLine(to: CGPoint(x: minX + c, y: maxY))
    p.addCurve(to: CGPoint(x: minX, y: maxY - c),
               control1: CGPoint(x: minX + k, y: maxY),
               control2: CGPoint(x: minX, y: maxY - k))
    p.addLine(to: CGPoint(x: minX, y: minY + c))
    p.addCurve(to: CGPoint(x: minX + c, y: minY),
               control1: CGPoint(x: minX, y: minY + k),
               control2: CGPoint(x: minX + k, y: minY))
    p.closeSubpath()
    return p
}

/// Builds a smooth rounded document path with a chamfered top-right fold.
func documentPath(in rect: CGRect, cornerRadius r: CGFloat, foldSize f: CGFloat) -> CGPath {
    let minX = rect.minX, maxX = rect.maxX
    let minY = rect.minY, maxY = rect.maxY
    let p = CGMutablePath()
    p.move(to: CGPoint(x: minX + r, y: minY))
    p.addLine(to: CGPoint(x: maxX - r, y: minY))
    p.addQuadCurve(to: CGPoint(x: maxX, y: minY + r), control: CGPoint(x: maxX, y: minY))
    p.addLine(to: CGPoint(x: maxX, y: maxY - f))
    p.addLine(to: CGPoint(x: maxX - f, y: maxY))
    p.addLine(to: CGPoint(x: minX + r, y: maxY))
    p.addQuadCurve(to: CGPoint(x: minX, y: maxY - r), control: CGPoint(x: minX, y: maxY))
    p.addLine(to: CGPoint(x: minX, y: minY + r))
    p.addQuadCurve(to: CGPoint(x: minX + r, y: minY), control: CGPoint(x: minX, y: minY))
    p.closeSubpath()
    return p
}

func makeColor(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [r, g, b, a])!
}

func renderIcon(size: CGFloat, to path: String) {
    let px = Int(size)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(
        data: nil,
        width: px,
        height: px,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Failed to create CGContext")
    }

    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // Normalize coordinate space to 1024x1024 so every proportion scales identically.
    let s = size / 1024.0
    ctx.scaleBy(x: s, y: s)

    // macOS HIG icon grid: 824x824 squircle centered in 1024x1024 canvas
    let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = squirclePath(in: tileRect)

    // 1. Soft ambient drop shadow beneath the squircle tile
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 34, color: makeColor(0.02, 0.04, 0.10, 0.42))
    ctx.addPath(tilePath)
    ctx.setFillColor(makeColor(0.07, 0.09, 0.14, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle tile
    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()

    // 2. Deep Obsidian-Midnight gradient base
    let baseColors = [
        makeColor(0.145, 0.180, 0.275, 1.0), // Top luminous midnight slate
        makeColor(0.085, 0.108, 0.175, 1.0), // Mid indigo obsidian
        makeColor(0.050, 0.065, 0.112, 1.0), // Deep bottom anchor
    ] as CFArray
    let baseGrad = CGGradient(colorsSpace: cs, colors: baseColors, locations: [0.0, 0.52, 1.0])!
    ctx.drawLinearGradient(baseGrad,
                           start: CGPoint(x: 512, y: tileRect.maxY),
                           end: CGPoint(x: 512, y: tileRect.minY),
                           options: [])

    // 3. Subtle atmospheric aurora radial glow behind the document (upper-left & lower-right depth)
    let glowColors = [
        makeColor(0.22, 0.56, 1.00, 0.34),
        makeColor(0.18, 0.42, 0.92, 0.12),
        makeColor(0.10, 0.20, 0.50, 0.00),
    ] as CFArray
    let glowGrad = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 0.48, 1.0])!
    ctx.drawRadialGradient(glowGrad,
                           startCenter: CGPoint(x: 420, y: 630),
                           startRadius: 10,
                           endCenter: CGPoint(x: 450, y: 560),
                           endRadius: 480,
                           options: [])

    let tealGlowColors = [
        makeColor(0.14, 0.85, 0.72, 0.22),
        makeColor(0.10, 0.65, 0.80, 0.06),
        makeColor(0.05, 0.25, 0.40, 0.00),
    ] as CFArray
    let tealGlow = CGGradient(colorsSpace: cs, colors: tealGlowColors, locations: [0.0, 0.5, 1.0])!
    ctx.drawRadialGradient(tealGlow,
                           startCenter: CGPoint(x: 685, y: 310),
                           startRadius: 10,
                           endCenter: CGPoint(x: 685, y: 310),
                           endRadius: 340,
                           options: [])

    // 4. Back frosted-glass companion sheet (creates layered "instant file" depth)
    ctx.saveGState()
    ctx.translateBy(x: 446, y: 530)
    ctx.rotate(by: 0.145) // ~8.3 deg subtle tilt
    let backRect = CGRect(x: -188, y: -232, width: 376, height: 464)
    let backPath = documentPath(in: backRect, cornerRadius: 40, foldSize: 84)
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 26, color: makeColor(0.0, 0.02, 0.08, 0.38))
    ctx.addPath(backPath)
    ctx.setFillColor(makeColor(0.56, 0.74, 1.00, 0.19))
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(backPath)
    ctx.setStrokeColor(makeColor(0.84, 0.93, 1.0, 0.34))
    ctx.setLineWidth(3.2)
    ctx.strokePath()
    ctx.restoreGState()

    // 5. Foreground crisp pearl-ivory document sheet
    let docRect = CGRect(x: 282, y: 268, width: 416, height: 504)
    let foldSize: CGFloat = 104
    let docRadius: CGFloat = 44
    let docPath = documentPath(in: docRect, cornerRadius: docRadius, foldSize: foldSize)

    // Sheet drop shadow onto obsidian glass
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -22), blur: 42, color: makeColor(0.01, 0.02, 0.07, 0.55))
    ctx.addPath(docPath)
    ctx.setFillColor(makeColor(1, 1, 1, 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Sheet surface gradient (pearl white to soft cool alabaster)
    ctx.saveGState()
    ctx.addPath(docPath)
    ctx.clip()
    let docColors = [
        makeColor(1.00, 1.00, 1.00, 1.0),
        makeColor(0.955, 0.968, 0.992, 1.0),
        makeColor(0.895, 0.922, 0.968, 1.0),
    ] as CFArray
    let docGrad = CGGradient(colorsSpace: cs, colors: docColors, locations: [0.0, 0.55, 1.0])!
    ctx.drawLinearGradient(docGrad,
                           start: CGPoint(x: docRect.minX, y: docRect.maxY),
                           end: CGPoint(x: docRect.maxX, y: docRect.minY),
                           options: [])

    // Subtle soft shadow underneath the folded dog-ear flap
    ctx.saveGState()
    let foldCorner = CGPoint(x: docRect.maxX - foldSize, y: docRect.maxY)
    let foldOuter = CGPoint(x: docRect.maxX, y: docRect.maxY - foldSize)
    let foldInner = CGPoint(x: docRect.maxX - foldSize, y: docRect.maxY - foldSize)

    let flapShadow = CGMutablePath()
    flapShadow.move(to: foldCorner)
    flapShadow.addLine(to: foldOuter)
    flapShadow.addLine(to: CGPoint(x: foldInner.x, y: foldInner.y - 26))
    flapShadow.closeSubpath()
    ctx.addPath(flapShadow)
    ctx.setFillColor(makeColor(0.18, 0.27, 0.45, 0.10))
    ctx.fillPath()
    ctx.restoreGState()

    // Folded dog-ear flap (translucent satin silver-blue gradient)
    let flapPath = CGMutablePath()
    let flapR: CGFloat = 18
    flapPath.move(to: foldCorner)
    flapPath.addLine(to: CGPoint(x: foldInner.x, y: foldInner.y + flapR))
    flapPath.addQuadCurve(to: CGPoint(x: foldInner.x + flapR, y: foldInner.y), control: foldInner)
    flapPath.addLine(to: foldOuter)
    flapPath.closeSubpath()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: -4, height: -6), blur: 12, color: makeColor(0.12, 0.20, 0.36, 0.22))
    ctx.addPath(flapPath)
    ctx.setFillColor(makeColor(0.84, 0.89, 0.97, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(flapPath)
    ctx.clip()
    let flapColors = [
        makeColor(0.88, 0.92, 0.98, 1.0),
        makeColor(0.74, 0.82, 0.94, 1.0),
    ] as CFArray
    let flapGrad = CGGradient(colorsSpace: cs, colors: flapColors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(flapGrad,
                           start: foldInner,
                           end: CGPoint(x: docRect.maxX - foldSize * 0.45, y: docRect.maxY - foldSize * 0.45),
                           options: [])
    ctx.restoreGState()

    // Crisp minimal typography lines on the sheet (hidden at 16px for optical clarity)
    if size >= 32 {
        let barH: CGFloat = (size <= 48) ? 26 : 20
        // Gradient accent header bar harmonizing with the medallion
        let accentRect = CGRect(x: docRect.minX + 66, y: docRect.maxY - 178, width: 178, height: barH)
        let accentPath = CGPath(roundedRect: accentRect, cornerWidth: barH * 0.5, cornerHeight: barH * 0.5, transform: nil)
        ctx.saveGState()
        ctx.addPath(accentPath)
        ctx.clip()
        let accentColors = [
            makeColor(0.14, 0.80, 0.80, 0.95),
            makeColor(0.16, 0.48, 0.96, 0.95),
        ] as CFArray
        let accentGrad = CGGradient(colorsSpace: cs, colors: accentColors, locations: [0.0, 1.0])!
        ctx.drawLinearGradient(accentGrad,
                               start: CGPoint(x: accentRect.minX, y: accentRect.midY),
                               end: CGPoint(x: accentRect.maxX, y: accentRect.midY),
                               options: [])
        ctx.restoreGState()

        let lineSpecs: [(CGFloat, CGFloat, CGColor)] = [
            (docRect.maxY - 238, 252, makeColor(0.38, 0.46, 0.58, 0.28)),
            (docRect.maxY - 294, 210, makeColor(0.38, 0.46, 0.58, 0.22)),
            (docRect.maxY - 350, 148, makeColor(0.38, 0.46, 0.58, 0.16)),
        ]
        for (y, w, col) in lineSpecs {
            let rBar = CGRect(x: docRect.minX + 66, y: y, width: w, height: barH)
            let pBar = CGPath(roundedRect: rBar, cornerWidth: barH * 0.5, cornerHeight: barH * 0.5, transform: nil)
            ctx.addPath(pBar)
            ctx.setFillColor(col)
            ctx.fillPath()
        }
    }

    // Subtle crisp inner highlight along top/left edges of the white sheet
    ctx.addPath(docPath)
    ctx.setStrokeColor(makeColor(1, 1, 1, 0.95))
    ctx.setLineWidth(3.0)
    ctx.strokePath()
    ctx.restoreGState()

    // 6. Sculpted Luminous Emerald-Teal / Azure Jewel "+" Medallion
    let badgeD: CGFloat = 252
    let badgeCenter = CGPoint(x: 684, y: 316)
    let badgeRect = CGRect(x: badgeCenter.x - badgeD * 0.5,
                           y: badgeCenter.y - badgeD * 0.5,
                           width: badgeD,
                           height: badgeD)
    let badgePath = CGPath(ellipseIn: badgeRect, transform: nil)

    // Badge drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: makeColor(0.02, 0.14, 0.22, 0.52))
    ctx.addPath(badgePath)
    ctx.setFillColor(makeColor(0.10, 0.68, 0.85, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Badge gradient fill (vibrant aurora cyan-emerald to cobalt-teal)
    ctx.saveGState()
    ctx.addPath(badgePath)
    ctx.clip()
    let badgeColors = [
        makeColor(0.24, 0.92, 0.72, 1.0), // Luminous mint-aurora top-left
        makeColor(0.08, 0.72, 0.88, 1.0), // Rich cyan mid
        makeColor(0.12, 0.45, 0.94, 1.0), // Deep azure bottom-right
    ] as CFArray
    let badgeGrad = CGGradient(colorsSpace: cs, colors: badgeColors, locations: [0.0, 0.48, 1.0])!
    ctx.drawLinearGradient(badgeGrad,
                           start: CGPoint(x: badgeRect.minX, y: badgeRect.maxY),
                           end: CGPoint(x: badgeRect.maxX, y: badgeRect.minY),
                           options: [])

    // Subtle inner top specular arc inside badge
    let innerBadgeRect = badgeRect.insetBy(dx: 3.5, dy: 3.5)
    ctx.addEllipse(in: innerBadgeRect)
    ctx.setStrokeColor(makeColor(1, 1, 1, 0.45))
    ctx.setLineWidth(5.0)
    ctx.strokePath()
    ctx.restoreGState()

    // Crisp white "+" glyph centered inside medallion
    let arm: CGFloat = 56
    let strokeW: CGFloat = (size <= 48) ? 28 : 24
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -3), blur: 6, color: makeColor(0.02, 0.16, 0.28, 0.28))
    ctx.setStrokeColor(makeColor(1, 1, 1, 0.98))
    ctx.setLineWidth(strokeW)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: badgeCenter.x - arm, y: badgeCenter.y))
    ctx.addLine(to: CGPoint(x: badgeCenter.x + arm, y: badgeCenter.y))
    ctx.move(to: CGPoint(x: badgeCenter.x, y: badgeCenter.y - arm))
    ctx.addLine(to: CGPoint(x: badgeCenter.x, y: badgeCenter.y + arm))
    ctx.strokePath()
    ctx.restoreGState()

    // 7. Outer macOS glass bezel specular rim inside the squircle clip
    ctx.saveGState()
    let rimColors = [
        makeColor(1.0, 1.0, 1.0, 0.30),
        makeColor(1.0, 1.0, 1.0, 0.08),
        makeColor(1.0, 1.0, 1.0, 0.03),
    ] as CFArray
    let rimGrad = CGGradient(colorsSpace: cs, colors: rimColors, locations: [0.0, 0.45, 1.0])!
    ctx.addPath(tilePath)
    ctx.setLineWidth(6.0)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    ctx.drawLinearGradient(rimGrad,
                           start: CGPoint(x: tileRect.minX, y: tileRect.maxY),
                           end: CGPoint(x: tileRect.maxX, y: tileRect.minY),
                           options: [])
    ctx.restoreGState()

    ctx.restoreGState() // End squircle clip

    guard let cgImg = ctx.makeImage() else {
        fatalError("Failed to make CGImage")
    }
    let rep = NSBitmapImageRep(cgImage: cgImg)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG")
    }
    try! png.write(to: URL(fileURLWithPath: path))
}

let args = CommandLine.arguments
if args.count < 2 {
    fputs("Usage: gen_icon.swift <iconset_dir> [--preview <preview_png>]\n", stderr)
    exit(1)
}

let outDir = args[1]
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let specs: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, sz) in specs {
    renderIcon(size: sz, to: (outDir as NSString).appendingPathComponent(name))
}

if args.count >= 4 && args[2] == "--preview" {
    renderIcon(size: 1024, to: args[3])
}
