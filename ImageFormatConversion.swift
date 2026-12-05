import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers
import PDFKit

// CONVERT IMAGE-FORMATS-01: 메뉴와 실제 변환의 입력 판정을 공유합니다.
// 확장자는 후보 판정에만 사용하고, 실제 디코딩/출력 검증은 macOS ImageIO로 합니다.
enum FavoriteImageFormats {
    static let extensions: Set<String> = [
        "jpg", "jpeg", "jpe", "jfif", "png", "heic", "heif", "hif", "webp", "avif",
        "tif", "tiff", "bmp", "dib", "gif", "ico", "icns", "jp2", "j2k", "jpf", "jpx",
        "psd", "tga", "pict", "pct", "pbm", "pgm", "ppm", "pnm",
        "arw", "sr2", "srf", "cr2", "cr3", "crw", "nef", "nrw", "dng", "orf",
        "raf", "rw2", "pef", "srw", "rwl", "3fr", "erf", "mef", "mos", "mrw", "x3f"
    ]
    static let outputExtensions: Set<String> = [
        "jpg", "jpeg", "png", "webp", "heic", "tiff", "bmp", "pdf", "icns"
    ]
    static func contains(_ ext: String) -> Bool {
        extensions.contains(ext.lowercased())
    }
    static func isImage(_ url: URL) -> Bool {
        contains(url.pathExtension) && !url.hasDirectoryPath
    }
}

// 별도 동기식 엔진: 호출자는 백그라운드에서 한 장씩 처리.
// 원본 쓰기 금지. 같은 폴더 임시 파일로 완성/형식 확인 후 새로운 이름으로 이동.
enum FavoriteStillImageConverter {
    private static let noCache: [CFString: Any] = [kCGImageSourceShouldCache: false]
    private static let maxSourcePixels: Double = 120_000_000

    enum ConversionError: LocalizedError {
        case unsupported, oversized, decode, encode, invalidOutput
        var errorDescription: String? {
            switch self {
            case .unsupported: return "지원하지 않는 이미지 또는 출력 형식입니다."
            case .oversized: return "이미지가 안전 변환 크기(1억 2천만 픽셀)를 초과합니다."
            case .decode: return "macOS에서 이미지를 읽을 수 없습니다. 카메라 RAW/HEIF 호환성을 확인해 주세요."
            case .encode: return "선택한 형식으로 저장하지 못했습니다."
            case .invalidOutput: return "출력 파일의 형식 검증에 실패했습니다."
            }
        }
    }

    private struct Decoded {
        let image: CGImage
        let properties: [String: Any]
    }

    private static func decode(_ url: URL) throws -> Decoded {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, noCache as CFDictionary),
              CGImageSourceGetCount(src) > 0 else { throw ConversionError.decode }
        let primary = CGImageSourceGetPrimaryImageIndex(src)
        let index = primary < CGImageSourceGetCount(src) ? primary : 0
        guard let props = CGImageSourceCopyPropertiesAtIndex(src, index, nil) as? [String: Any],
              let w = props[kCGImagePropertyPixelWidth as String] as? Int,
              let h = props[kCGImagePropertyPixelHeight as String] as? Int,
              w > 0, h > 0 else { throw ConversionError.decode }
        guard Double(w) * Double(h) <= maxSourcePixels, max(w, h) <= 32768 else {
            throw ConversionError.oversized
        }
        // 방향 정보를 실제 픽셀에 적용하여 세로 사진도 올바르게 출력합니다.
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(w, h),
            kCGImageSourceShouldCacheImmediately: false
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, index, opts as CFDictionary)
        else { throw ConversionError.decode }
        return Decoded(image: cg, properties: props)
    }

    private static func type(_ ext: String) -> String? {
        switch ext {
        case "jpg", "jpeg": return UTType.jpeg.identifier
        case "png": return UTType.png.identifier
        case "heic": return UTType.heic.identifier
        case "tiff": return UTType.tiff.identifier
        case "bmp": return UTType.bmp.identifier
        case "webp": return "org.webmproject.webp"
        case "icns": return "com.apple.icns"
        default: return nil
        }
    }

    private static func metadata(_ decoded: Decoded, quality: Double) -> [String: Any] {
        // Keep only relevant metadata, not the original container's format-specific dimensions.
        var result: [String: Any] = [:]
        for key in [kCGImagePropertyExifDictionary, kCGImagePropertyTIFFDictionary,
                    kCGImagePropertyIPTCDictionary, kCGImagePropertyGPSDictionary] {
            if let value = decoded.properties[key as String] { result[key as String] = value }
        }
        if var exif = result[kCGImagePropertyExifDictionary as String] as? [String: Any] {
            exif[kCGImagePropertyExifPixelXDimension as String] = decoded.image.width
            exif[kCGImagePropertyExifPixelYDimension as String] = decoded.image.height
            result[kCGImagePropertyExifDictionary as String] = exif
        }
        if var tiff = result[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            tiff["Orientation"] = 1
            result[kCGImagePropertyTIFFDictionary as String] = tiff
        }
        result[kCGImagePropertyOrientation as String] = 1
        result[kCGImagePropertyPixelWidth as String] = decoded.image.width
        result[kCGImagePropertyPixelHeight as String] = decoded.image.height
        result[kCGImageDestinationLossyCompressionQuality as String] = quality
        return result
    }

    private static func writeImage(_ decoded: Decoded, uti: String, url: URL, quality: Double) -> Bool {
        guard let writer = CGImageDestinationCreateWithURL(url as CFURL, uti as CFString, 1, nil)
        else { return false }
        CGImageDestinationAddImage(writer, decoded.image, metadata(decoded, quality: quality) as CFDictionary)
        return CGImageDestinationFinalize(writer)
    }

    private static func run(_ executable: String, _ args: [String]) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = args
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch { return false }
    }

    static func convert(_ input: URL, to ext: String, quality: Double, ffmpeg: String?) throws -> URL {
        let ext = ext.lowercased()
        guard FavoriteImageFormats.isImage(input), FavoriteImageFormats.outputExtensions.contains(ext)
        else { throw ConversionError.unsupported }
        let decoded = try decode(input)
        let q = max(0.01, min(1.0, quality))
        let folder = input.deletingLastPathComponent()
        let stem = input.deletingPathExtension().lastPathComponent
        let token = UUID().uuidString
        let temp = folder.appendingPathComponent(".00Favorite-convert-\(token).\(ext)")
        let intermediate = folder.appendingPathComponent(".00Favorite-convert-\(token)-source.png")
        let fm = FileManager.default
        defer {
            try? fm.removeItem(at: temp)
            try? fm.removeItem(at: intermediate)
        }
        if ext == "pdf" {
            let image = NSImage(cgImage: decoded.image,
                                size: NSSize(width: decoded.image.width, height: decoded.image.height))
            guard let page = PDFPage(image: image) else { throw ConversionError.encode }
            let pdf = PDFDocument()
            pdf.insert(page, at: 0)
            guard pdf.write(to: temp), PDFDocument(url: temp)?.pageCount == 1
            else { throw ConversionError.invalidOutput }
        } else {
            guard let uti = type(ext) else { throw ConversionError.unsupported }
            var saved = writeImage(decoded, uti: uti, url: temp, quality: q)
            if !saved && (ext == "webp" || ext == "icns") {
                // ImageIO can read WebP on macOS but its encoder may be absent.
                // Feed FFmpeg/sips a verified PNG rather than the camera HEIF container.
                try? fm.removeItem(at: temp)
                guard writeImage(decoded, uti: UTType.png.identifier, url: intermediate, quality: 1)
                else { throw ConversionError.encode }
                if ext == "webp", let ffmpeg = ffmpeg {
                    saved = run(ffmpeg, ["-nostdin", "-v", "error", "-n", "-i", intermediate.path,
                                         "-frames:v", "1", "-c:v", "libwebp",
                                         "-quality", String(Int((q * 100).rounded())), temp.path])
                } else if ext == "icns" {
                    saved = run("/usr/bin/sips", ["-s", "format", "icns", intermediate.path, "--out", temp.path])
                }
            }
            guard saved else { throw ConversionError.encode }
            guard let check = CGImageSourceCreateWithURL(temp as CFURL, noCache as CFDictionary),
                  CGImageSourceGetCount(check) > 0,
                  let actualType = CGImageSourceGetType(check),
                  (actualType as String) == uti
            else { throw ConversionError.invalidOutput }
        }
        // Destination always differs from original, including when input is already the target format.
        var dest = folder.appendingPathComponent("\(stem).\(ext)")
        var counter = 1
        while fm.fileExists(atPath: dest.path) || dest.standardizedFileURL == input.standardizedFileURL {
            dest = folder.appendingPathComponent("\(stem)_\(counter).\(ext)")
            counter += 1
        }
        try fm.moveItem(at: temp, to: dest)
        if let attrs = try? fm.attributesOfItem(atPath: input.path) {
            var dates: [FileAttributeKey: Any] = [:]
            for key in [FileAttributeKey.creationDate, .modificationDate] {
                if let date = attrs[key] { dates[key] = date }
            }
            try? fm.setAttributes(dates, ofItemAtPath: dest.path)
        }
        return dest
    }
}
