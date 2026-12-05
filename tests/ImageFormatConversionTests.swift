import Foundation
import AppKit
import ImageIO
import UniformTypeIdentifiers
import PDFKit

@main
struct ImageFormatConversionTests {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("favorite-formats-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let color = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(data: nil, width: 320, height: 240, bitsPerComponent: 8,
                            bytesPerRow: 0, space: color,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.setFillColor(red: 0.8, green: 0.3, blue: 0.2, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
        let img = ctx.makeImage()!
        func fixture(_ name: String, uti: String, orientation: Int = 1) throws -> URL {
            let file = root.appendingPathComponent(name)
            guard let writer = CGImageDestinationCreateWithURL(file as CFURL, uti as CFString, 1, nil)
            else { fatalError("fixture writer unavailable: \(uti)") }
            CGImageDestinationAddImage(writer, img, [kCGImagePropertyOrientation as String: orientation] as CFDictionary)
            precondition(CGImageDestinationFinalize(writer), "fixture encode failed")
            return file
        }
        for alias in ["hif", "HIF", "heif", "HEIC", "tif", "JFIF", "rw2", "psd"] {
            precondition(FavoriteImageFormats.contains(alias), "extension \(alias)")
        }
        precondition(!FavoriteImageFormats.contains("mp4"))
        precondition(!FavoriteImageFormats.contains("txt"))
        let heic = try fixture("camera.heic", uti: UTType.heic.identifier)
        let hif = root.appendingPathComponent("camera.HIF")
        try fm.copyItem(at: heic, to: hif)
        let heif = root.appendingPathComponent("camera.heif")
        try fm.copyItem(at: heic, to: heif)
        let tiff = try fixture("scan.TIF", uti: UTType.tiff.identifier)
        let jfif = try fixture("photo.JFIF", uti: UTType.jpeg.identifier)
        let rotated = try fixture("portrait.jpg", uti: UTType.jpeg.identifier, orientation: 6)
        let original = try Data(contentsOf: hif)
        let converted = try FavoriteStillImageConverter.convert(hif, to: "jpg", quality: 0.92, ffmpeg: nil)
        precondition(converted.pathExtension == "jpg" && converted != hif)
        let second = try FavoriteStillImageConverter.convert(hif, to: "jpg", quality: 0.92, ffmpeg: nil)
        precondition(second != converted && second != hif, "collision")
        let png = try FavoriteStillImageConverter.convert(hif, to: "png", quality: 1, ffmpeg: nil)
        let source = CGImageSourceCreateWithURL(png as CFURL, nil)!
        precondition(CGImageSourceGetType(source)! as String == UTType.png.identifier)
        let bytesAfter = try Data(contentsOf: hif)
        precondition(bytesAfter == original, "original was changed")
        for input in [heif, tiff, jfif] {
            let out = try FavoriteStillImageConverter.convert(input, to: "png", quality: 1, ffmpeg: nil)
            precondition(fm.fileExists(atPath: out.path))
        }
        let portrait = try FavoriteStillImageConverter.convert(rotated, to: "png", quality: 1, ffmpeg: nil)
        let portraitSource = CGImageSourceCreateWithURL(portrait as CFURL, nil)!
        let portraitImage = CGImageSourceCreateImageAtIndex(portraitSource, 0, nil)!
        precondition(portraitImage.width == 240 && portraitImage.height == 320, "EXIF rotation")
        let pdf = try FavoriteStillImageConverter.convert(hif, to: "pdf", quality: 1, ffmpeg: nil)
        precondition(PDFDocument(url: pdf)?.pageCount == 1)
        let bad = root.appendingPathComponent("broken.hif")
        try Data("invalid image".utf8).write(to: bad)
        do {
            _ = try FavoriteStillImageConverter.convert(bad, to: "jpg", quality: 1, ffmpeg: nil)
            fatalError("invalid input accepted")
        } catch { }
        precondition(!fm.fileExists(atPath: root.appendingPathComponent("broken.jpg").path))
        let files = try fm.contentsOfDirectory(atPath: root.path)
        precondition(!files.contains { $0.hasPrefix(".00Favorite-convert-") }, "temporary file remains")
        print("PASS: generated HEIC as HIF/HEIF, TIFF alias, JFIF, JPG/PNG/PDF, orientation, collision, original unchanged, invalid input and cleanup")
    }
}
