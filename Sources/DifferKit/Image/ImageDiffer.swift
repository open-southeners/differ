import AppKit
import CoreGraphics
import Foundation
import ImageIO

/// A decoded image plus the facts worth showing next to it.
public struct LoadedImage: @unchecked Sendable, Identifiable {
    /// Unique per load, so views can tell one image from the next.
    public let id = UUID()
    public var cgImage: CGImage
    public var pixelWidth: Int { cgImage.width }
    public var pixelHeight: Int { cgImage.height }
    public var fileSize: Int?
    /// Uniform type identifier of the source (e.g. `public.png`).
    public var typeIdentifier: String?
    public var colorModel: String?
    public var bitsPerComponent: Int { cgImage.bitsPerComponent }
    public var hasAlpha: Bool {
        switch cgImage.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: false
        default: true
        }
    }
    public var dpi: Double?
    /// Frames in an animated GIF/PNG/HEIC or pages in a TIFF.
    public var frameCount: Int
    /// Every property the file carries (EXIF, TIFF, GPS, colour profile…), flattened to text.
    public var metadata: ImageMetadata

    public init(cgImage: CGImage, fileSize: Int? = nil, typeIdentifier: String? = nil,
                colorModel: String? = nil, dpi: Double? = nil, frameCount: Int = 1,
                metadata: ImageMetadata = ImageMetadata()) {
        self.cgImage = cgImage
        self.fileSize = fileSize
        self.typeIdentifier = typeIdentifier
        self.colorModel = colorModel
        self.dpi = dpi
        self.frameCount = frameCount
        self.metadata = metadata
    }
}

public enum ImageLoadError: Error, LocalizedError {
    case unreadable(String)

    public var errorDescription: String? {
        switch self {
        case let .unreadable(name): "Couldn't decode “\(name)” as an image."
        }
    }
}

public enum ImageLoader {
    /// Decodes anything Image I/O reads (PNG, JPEG, HEIC, WebP, AVIF, TIFF, GIF, BMP, ICO, camera RAW, …), and SVG through AppKit.
    public static func load(url: URL) throws -> LoadedImage {
        let data = try Data(contentsOf: url)
        return try load(data: data, name: url.lastPathComponent)
    }

    public static func load(data: Data, name: String = "image") throws -> LoadedImage {
        if let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: true] as CFDictionary),
           CGImageSourceGetCount(source) > 0,
           let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) {
            let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
            let dpi = props[kCGImagePropertyDPIWidth] as? Double
            return LoadedImage(
                cgImage: image,
                fileSize: data.count,
                typeIdentifier: CGImageSourceGetType(source) as String?,
                colorModel: props[kCGImagePropertyColorModel] as? String,
                dpi: dpi,
                frameCount: CGImageSourceGetCount(source),
                metadata: ImageMetadata(source: source)
            )
        }
        // SVG and anything else AppKit can draw.
        if let nsImage = NSImage(data: data), nsImage.isValid {
            var rect = CGRect(origin: .zero, size: nsImage.size)
            if let image = nsImage.cgImage(forProposedRect: &rect, context: nil, hints: nil) {
                let metadata = ImageMetadata(values: [
                    MetadataField(group: "Image", key: "Pixel Width"): String(image.width),
                    MetadataField(group: "Image", key: "Pixel Height"): String(image.height),
                    MetadataField(group: "Image", key: "File Size"): String(data.count),
                ])
                return LoadedImage(cgImage: image, fileSize: data.count, typeIdentifier: nil, colorModel: "RGB", metadata: metadata)
            }
        }
        throw ImageLoadError.unreadable(name)
    }
}

/// The outcome of comparing two images pixel by pixel.
public struct ImageDiffResult: @unchecked Sendable {
    /// Width and height of the compared canvas (the larger of both images).
    public var width: Int
    public var height: Int
    public var changedPixels: Int
    public var totalPixels: Int
    /// The smallest rectangle (top-left origin, in pixels) holding every changed pixel.
    public var changedBounds: CGRect?
    /// The largest perceptual difference among changed pixels, 0…1.
    public var maxDelta: Double
    /// Changed pixels coloured by how much they changed, over a dimmed copy of the new image.
    public var heatmap: CGImage
    public var sizesDiffer: Bool

    public var changedFraction: Double {
        totalPixels == 0 ? 0 : Double(changedPixels) / Double(totalPixels)
    }

    public var isIdentical: Bool { changedPixels == 0 && !sizesDiffer }
}

/// How strict a pixel comparison is.
public struct ImageDiffOptions: Sendable, Hashable {
    public static let defaultThreshold = 0.05

    /// Perceptual colour difference (0…1) at or below which a pixel counts as unchanged.
    /// 0 marks any change at all; 0.05 is about the smallest difference people notice at a glance.
    public var threshold: Double
    /// Ignores the faint speckle and edge ringing that lossy compression (JPEG, HEIC…) and resampling leave behind.
    public var ignoreNoise: Bool

    public init(threshold: Double = defaultThreshold, ignoreNoise: Bool = true) {
        self.threshold = threshold
        self.ignoreNoise = ignoreNoise
    }
}

public enum ImageDiffer {
    /// How much a sharp edge present in both images raises the threshold around it, as a share of the edge's contrast.
    static let edgeAllowance: Float = 0.3

    /// Compares two images aligned at their top-left corners.
    ///
    /// Pixels are compared by perceived colour difference (YIQ, as in pixelmatch) after compositing over white,
    /// and by alpha. With `ignoreNoise`, a pixel also has to differ across its 3×3 neighbourhood, by more
    /// where both images have a sharp edge: compression noise flickers from pixel to pixel and clusters on
    /// edges, while a real change is consistent. Only pixels that themselves differ are ever marked.
    public static func compare(_ old: CGImage, _ new: CGImage, options: ImageDiffOptions = ImageDiffOptions()) -> ImageDiffResult {
        let width = max(old.width, new.width)
        let height = max(old.height, new.height)
        let a = rgba(old, width: width, height: height)
        let b = rgba(new, width: width, height: height)
        let threshold = Float(max(0, options.threshold))

        var out = [UInt8](repeating: 0, count: width * height * 4)
        var changed = 0
        var maxDelta: Float = 0
        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1

        a.withUnsafeBufferPointer { pa in
            b.withUnsafeBufferPointer { pb in
                out.withUnsafeMutableBufferPointer { po in
                    var field = options.ignoreNoise ? NoiseField(old: pa, new: pb, width: width, height: height) : nil
                    for y in 0 ..< height {
                        field?.prepare(row: y)
                        let row = y * width * 4
                        for x in 0 ..< width {
                            let i = row + x * 4
                            let delta = pixelDelta(pa, pb, i)
                            var isChanged = delta > threshold
                            if isChanged, let field {
                                isChanged = field.blurredDelta(x: x, y: y) > threshold + edgeAllowance * field.sharedEdge(x: x, y: y)
                            }
                            if isChanged {
                                changed += 1
                                if delta > maxDelta { maxDelta = delta }
                                if x < minX { minX = x }
                                if x > maxX { maxX = x }
                                if y < minY { minY = y }
                                if y > maxY { maxY = y }
                                let (r, g, bl) = heat(delta)
                                po[i] = r; po[i + 1] = g; po[i + 2] = bl; po[i + 3] = 255
                            } else {
                                // Unchanged: a dim grey copy of the new image keeps the picture readable.
                                let luma = (Int(pb[i]) * 299 + Int(pb[i + 1]) * 587 + Int(pb[i + 2]) * 114) / 1000
                                let alpha = Int(pb[i + 3])
                                let grey = UInt8(18 + luma * alpha / 255 / 5)
                                po[i] = grey; po[i + 1] = grey; po[i + 2] = grey; po[i + 3] = 255
                            }
                        }
                    }
                }
            }
        }

        let bounds: CGRect? = maxX >= 0
            ? CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
            : nil
        return ImageDiffResult(
            width: width, height: height,
            changedPixels: changed, totalPixels: width * height,
            changedBounds: bounds, maxDelta: Double(maxDelta),
            heatmap: makeImage(out, width: width, height: height),
            sizesDiffer: old.width != new.width || old.height != new.height
        )
    }

    /// Perceptual difference of the pixels at byte offset `i`, composited over white, 0…1.
    @inline(__always)
    static func pixelDelta(_ a: UnsafeBufferPointer<UInt8>, _ b: UnsafeBufferPointer<UInt8>, _ i: Int) -> Float {
        let da = Float(a[i + 3]) - Float(b[i + 3])
        // Premultiplied colour over white is c + (255 - alpha).
        return colorDelta(
            dr: Float(a[i]) - Float(b[i]) - da,
            dg: Float(a[i + 1]) - Float(b[i + 1]) - da,
            db: Float(a[i + 2]) - Float(b[i + 2]) - da,
            da: da
        )
    }

    /// The YIQ distance for a difference in RGB (0…255 per channel), or the alpha difference if larger; 0…1.
    @inline(__always)
    static func colorDelta(dr: Float, dg: Float, db: Float, da: Float) -> Float {
        let y = dr * 0.29889531 + dg * 0.58662247 + db * 0.11448223
        let i = dr * 0.59597799 - dg * 0.27417610 - db * 0.32180189
        let q = dr * 0.21147017 - dg * 0.52261711 + db * 0.31114694
        let color = ((0.5053 * y * y + 0.299 * i * i + 0.1957 * q * q) / 35215).squareRoot()
        return max(color, abs(da) / 255)
    }

    /// Yellow for small changes through orange and red to magenta for large ones.
    static func heat(_ delta: Float) -> (UInt8, UInt8, UInt8) {
        let t = min(1, delta / 0.5)
        if t < 0.5 {
            let k = t / 0.5
            return (255, UInt8(230 - 150 * k), UInt8(40 * (1 - k)))
        }
        let k = (t - 0.5) / 0.5
        return (255, UInt8(80 * (1 - k)), UInt8(200 * k))
    }

    /// Draws an image into an sRGB RGBA8 buffer of the given size, anchored top-left; the rest is transparent.
    static func rgba(_ image: CGImage, width: Int, height: Int) -> [UInt8] {
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        buffer.withUnsafeMutableBytes { raw in
            guard let context = CGContext(
                data: raw.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }
            context.interpolationQuality = .none
            // Bitmap memory starts at the top row; Core Graphics' origin is the bottom-left.
            context.draw(image, in: CGRect(x: 0, y: height - image.height, width: image.width, height: image.height))
        }
        return buffer
    }

    static func makeImage(_ pixels: [UInt8], width: Int, height: Int) -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
    }
}
