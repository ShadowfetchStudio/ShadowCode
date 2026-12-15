import CoreGraphics
import CoreText
import Foundation
import ShadowCodeKit
import SwiftUI

/// The ShadowCode app icon, drawn in code so it can be rendered sharply at every size:
/// a dark glass tile with a diagonal sheen and a red glow (the Shadow family look), red
/// corner brackets, and a chrome `</>` code glyph that sets it apart from the other
/// Shadow apps in the Dock.
public enum AppIconArt {
    public static func render(size: Int) -> CGImage? {
        let s = CGFloat(size)
        guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.setShouldAntialias(true)
        // Work in a 1024 grid, y down.
        context.translateBy(x: 0, y: s)
        context.scaleBy(x: s / 1024, y: -s / 1024)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
            CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
        }
        func gradient(_ stops: [(UInt32, CGFloat, CGFloat)]) -> CGGradient {
            CGGradient(colorsSpace: space, colors: stops.map { color($0.0, $0.1) } as CFArray, locations: stops.map(\.2))!
        }

        // Tile: macOS icon grid, 824 x 824 at (100, 100), continuous corners.
        let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
        let tile = CGPath(roundedRect: tileRect, cornerWidth: 185, cornerHeight: 185, transform: nil)
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: color(0x000000, 0.45))
        context.addPath(tile); context.setFillColor(color(0x05080F)); context.fillPath()
        context.restoreGState()

        context.saveGState()
        context.addPath(tile); context.clip()
        context.drawLinearGradient(gradient([(0x1B2A40, 1, 0), (0x0B1220, 1, 0.55), (0x04060B, 1, 1)]),
                                   start: CGPoint(x: 150, y: 100), end: CGPoint(x: 870, y: 924), options: [])
        // Red glow, lower right.
        context.drawRadialGradient(gradient([(0xFF3B1F, 0.55, 0), (0xC81E0E, 0.18, 0.55), (0x000000, 0, 1)]),
                                   startCenter: CGPoint(x: 900, y: 900), startRadius: 0,
                                   endCenter: CGPoint(x: 900, y: 900), endRadius: 560, options: [])
        // Glass sheen: a broad diagonal band.
        let sheen = CGMutablePath()
        sheen.move(to: CGPoint(x: 100, y: 610))
        sheen.addQuadCurve(to: CGPoint(x: 924, y: 170), control: CGPoint(x: 420, y: 250))
        sheen.addLine(to: CGPoint(x: 924, y: 100)); sheen.addLine(to: CGPoint(x: 100, y: 100)); sheen.closeSubpath()
        context.addPath(sheen); context.clip()
        context.drawLinearGradient(gradient([(0x9DB7DA, 0.20, 0), (0x5C7698, 0.08, 0.6), (0xFFFFFF, 0.02, 1)]),
                                   start: CGPoint(x: 100, y: 100), end: CGPoint(x: 600, y: 600), options: [])
        context.restoreGState()

        // Rim light.
        context.saveGState()
        context.addPath(tile)
        context.setLineWidth(5)
        context.replacePathWithStrokedPath(); context.clip()
        context.drawLinearGradient(gradient([(0x8FB2E0, 0.7, 0), (0x24344C, 0.2, 0.5), (0xFF5A3C, 0.6, 1)]),
                                   start: CGPoint(x: 100, y: 100), end: CGPoint(x: 924, y: 924), options: [])
        context.restoreGState()

        // Red corner brackets.
        let bracket = CGMutablePath()
        let inset: CGFloat = 238, arm: CGFloat = 92, r: CGFloat = 26
        for (cx, cy, dx, dy) in [(inset, inset, 1.0, 1.0), (1024 - inset, inset, -1.0, 1.0),
                                 (inset, 1024 - inset, 1.0, -1.0), (1024 - inset, 1024 - inset, -1.0, -1.0)] {
            bracket.move(to: CGPoint(x: cx, y: cy + dy * arm))
            bracket.addLine(to: CGPoint(x: cx, y: cy + dy * r))
            bracket.addQuadCurve(to: CGPoint(x: cx + dx * r, y: cy), control: CGPoint(x: cx, y: cy))
            bracket.addLine(to: CGPoint(x: cx + dx * arm, y: cy))
        }
        context.saveGState()
        context.setShadow(offset: .zero, blur: 28, color: color(0xFF3B1F, 0.9))
        context.addPath(bracket)
        context.setLineWidth(22); context.setLineCap(.round); context.setLineJoin(.round)
        context.setStrokeColor(color(0xFF4A2A)); context.strokePath()
        context.restoreGState()

        // Chrome </> glyph.
        let glyph = CGMutablePath()
        glyph.move(to: CGPoint(x: 405, y: 382)); glyph.addLine(to: CGPoint(x: 300, y: 512)); glyph.addLine(to: CGPoint(x: 405, y: 642))
        glyph.move(to: CGPoint(x: 619, y: 382)); glyph.addLine(to: CGPoint(x: 724, y: 512)); glyph.addLine(to: CGPoint(x: 619, y: 642))
        glyph.move(to: CGPoint(x: 560, y: 350)); glyph.addLine(to: CGPoint(x: 464, y: 674))
        let stroked = glyph.copy(strokingWithWidth: 64, lineCap: .round, lineJoin: .round, miterLimit: 10).normalized()
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: 14), blur: 22, color: color(0x000000, 0.7))
        context.addPath(stroked); context.setFillColor(color(0x30394A)); context.fillPath()
        context.restoreGState()
        context.saveGState()
        context.addPath(stroked); context.clip()
        context.drawLinearGradient(gradient([(0xFFFFFF, 1, 0), (0xC9D2DF, 1, 0.32), (0x6E7B8F, 1, 0.52), (0xE9EEF5, 1, 0.68), (0x8A97AA, 1, 1)]),
                                   start: CGPoint(x: 512, y: 318), end: CGPoint(x: 512, y: 706),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
        // Fine dark edge so the chrome reads on the glass.
        context.saveGState()
        context.addPath(stroked); context.setLineWidth(3); context.setStrokeColor(color(0x1A2130, 0.8)); context.strokePath()
        context.restoreGState()
        return context.makeImage()
    }
}

/// Exports agent glyph geometry as SVG (the vector masters).
public enum AgentArtExport {
    public static func svg(_ kind: AgentKind, compact: Bool) -> String {
        let entry = AgentPalette.colors[kind]!
        func hex(_ value: UInt32) -> String { String(format: "#%06X", value) }
        let rect = CGRect(x: 0, y: 0, width: 100, height: 100)
        let strokes = AgentGlyph(kind: kind, compact: compact).path(in: rect).cgPath.svgPathData
        let fills = AgentGlyph(kind: kind, compact: compact, filledParts: true).path(in: rect).cgPath.svgPathData
        let width = AgentGlyph.lineWidth(kind, compact: compact)
        return """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="100" height="100">
          <title>\(kind.displayName) (original ShadowCode badge, not an official logo)</title>
          <defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="\(hex(entry.top))"/><stop offset="1" stop-color="\(hex(entry.bottom))"/></linearGradient></defs>
          <rect width="100" height="100" rx="26" fill="url(#g)"/>
          <rect x="0.5" y="0.5" width="99" height="99" rx="25.5" fill="none" stroke="#FFFFFF" stroke-opacity="0.18"/>
          \(strokes.isEmpty ? "" : "<path d=\"\(strokes)\" fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"\(width)\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>")
          \(fills.isEmpty ? "" : "<path d=\"\(fills)\" fill=\"#FFFFFF\"/>")
        </svg>
        """
    }
}

extension CGPath {
    var svgPathData: String {
        var parts: [String] = []
        func f(_ p: CGPoint) -> String { String(format: "%.2f %.2f", p.x, p.y) }
        applyWithBlock { element in
            let points = element.pointee.points
            switch element.pointee.type {
            case .moveToPoint: parts.append("M\(f(points[0]))")
            case .addLineToPoint: parts.append("L\(f(points[0]))")
            case .addQuadCurveToPoint: parts.append("Q\(f(points[0])) \(f(points[1]))")
            case .addCurveToPoint: parts.append("C\(f(points[0])) \(f(points[1])) \(f(points[2]))")
            case .closeSubpath: parts.append("Z")
            @unknown default: break
            }
        }
        return parts.joined(separator: " ")
    }
}
