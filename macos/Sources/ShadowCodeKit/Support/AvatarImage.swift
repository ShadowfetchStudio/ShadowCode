import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Makes the private copy of an agent picture.
public enum AvatarImage {
    public static let pixels = 512
    public static let maxSourceBytes = 40 << 20

    /// Decodes `source` with ImageIO (PNG, JPEG, HEIC, TIFF…), applies EXIF orientation,
    /// crops to `crop` (unit rect, top-left origin; default: centred square), scales to
    /// 512 × 512 and writes a PNG with no metadata to `destination`.
    public static func normalize(_ source: URL, crop: CGRect?, to destination: URL) throws {
        let size = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size > 0, size <= maxSourceBytes else { throw ShadowError.invalidInput("Choose a picture smaller than 40 MB.") }
        guard let imageSource = CGImageSourceCreateWithURL(source as CFURL, nil), CGImageSourceGetCount(imageSource) > 0 else {
            throw ShadowError.invalidInput("ShadowCode can't read that file as a picture. Choose a PNG, JPEG or HEIC file.")
        }
        // The thumbnail API applies the orientation and decodes at a bounded size.
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 2048]
        guard let image = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            throw ShadowError.invalidInput("ShadowCode can't read that file as a picture. Choose a PNG, JPEG or HEIC file.")
        }
        let width = CGFloat(image.width), height = CGFloat(image.height)
        var rect: CGRect
        if let crop, crop.width > 0, crop.height > 0 {
            rect = CGRect(x: crop.minX * width, y: crop.minY * height, width: crop.width * width, height: crop.height * height)
        } else {
            let side = min(width, height)
            rect = CGRect(x: (width - side) / 2, y: (height - side) / 2, width: side, height: side)
        }
        rect = rect.integral.intersection(CGRect(x: 0, y: 0, width: width, height: height))
        guard rect.width >= 16, rect.height >= 16, let cropped = image.cropping(to: rect) else {
            throw ShadowError.invalidInput("That part of the picture is too small. Choose a larger part.")
        }
        guard let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw ShadowError.storage("Couldn't prepare the picture.")
        }
        context.interpolationQuality = .high
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
        guard let output = context.makeImage(),
              let writer = CGImageDestinationCreateWithURL(destination as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw ShadowError.storage("Couldn't save the picture.")
        }
        CGImageDestinationAddImage(writer, output, nil)
        guard CGImageDestinationFinalize(writer) else { throw ShadowError.storage("Couldn't save the picture.") }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: destination.path)
    }
}

/// What a measurement ran on, read from the system (no estimates).
public enum HardwareInfo {
    static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
    }

    public static var memoryBytes: Int64 { Int64(ProcessInfo.processInfo.physicalMemory) }

    public static var summary: String {
        let chip = sysctlString("machdep.cpu.brand_string") ?? "Apple silicon"
        let model = sysctlString("hw.model") ?? "Mac"
        let memory = ByteCountFormatter.string(fromByteCount: memoryBytes, countStyle: .memory)
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(chip), \(memory), \(model), macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }
}
