// Development tool, not shipped: renders the app icon set and the agent badge masters.
//   shadowcode-artwork <output folder>
import AppKit
import ImageIO
import ShadowCodeApp
import ShadowCodeKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor func writePNG(_ image: CGImage, to url: URL) throws {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw CocoaError(.fileWriteUnknown)
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
}

@MainActor func run() throws {
    guard CommandLine.arguments.count == 2 else {
        print("usage: shadowcode-artwork <output folder>"); exit(2)
    }
    let output = URL(fileURLWithPath: CommandLine.arguments[1])
    let iconset = output.appendingPathComponent("AppIcon.iconset")
    let agents = output.appendingPathComponent("Agents")
    try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: agents, withIntermediateDirectories: true)
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let pixels = points * scale
            guard let image = AppIconArt.render(size: pixels) else { throw CocoaError(.fileWriteUnknown) }
            let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
            try writePNG(image, to: iconset.appendingPathComponent(name))
        }
    }
    if let master = AppIconArt.render(size: 1024) { try writePNG(master, to: output.appendingPathComponent("ShadowCode-1024.png")) }
    // Hermes and OpenClaw use their official icons (Resources/AgentArt); only concept art is exported.
    for kind in AgentKind.allCases {
        if OfficialAgentArt.hasOfficialArt(kind) { continue }
        try AgentArtExport.svg(kind, compact: false).write(to: agents.appendingPathComponent("\(kind.rawValue).svg"), atomically: true, encoding: .utf8)
        try AgentArtExport.svg(kind, compact: true).write(to: agents.appendingPathComponent("\(kind.rawValue)-small.svg"), atomically: true, encoding: .utf8)
        for size in [16, 32, 64, 128, 256, 512] {
            let renderer = ImageRenderer(content: AgentAvatar(kind, size: CGFloat(size)))
            renderer.scale = 1
            if let image = renderer.cgImage { try writePNG(image, to: agents.appendingPathComponent("\(kind.rawValue)-\(size).png")) }
        }
    }
    let sheet = ImageRenderer(content: VStack(spacing: 16) {
        ForEach([64.0, 32, 16], id: \.self) { size in
            HStack(spacing: 16) { ForEach(AgentKind.allCases) { AgentAvatar($0, size: size) } }
        }
    }.padding(24).background(Color.white))
    sheet.scale = 2
    if let image = sheet.cgImage { try writePNG(image, to: output.appendingPathComponent("agents-sheet.png")) }
    print("wrote \(output.path)")
}

try MainActor.assumeIsolated { try run() }
