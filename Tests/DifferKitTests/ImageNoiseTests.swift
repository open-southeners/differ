import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import DifferKit

@Suite("Image noise")
struct ImageNoiseTests {
    /// A 96×96 picture with sharp shapes, which JPEG smears and rings around.
    func drawing(marker: Bool = false) -> CGImage {
        let size = 96
        let context = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(srgbRed: 0.98, green: 0.9, blue: 0.82, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        context.setFillColor(CGColor(srgbRed: 0.35, green: 0.2, blue: 0.5, alpha: 1))
        context.fillEllipse(in: CGRect(x: 8, y: 8, width: 40, height: 40))
        context.setFillColor(CGColor(srgbRed: 0.95, green: 0.6, blue: 0.25, alpha: 1))
        context.fill(CGRect(x: 56, y: 12, width: 30, height: 70))
        context.setStrokeColor(CGColor(srgbRed: 0.1, green: 0.1, blue: 0.1, alpha: 1))
        context.setLineWidth(2)
        context.strokeLineSegments(between: [CGPoint(x: 10, y: 80), CGPoint(x: 50, y: 60)])
        if marker {
            context.setFillColor(CGColor(srgbRed: 0.85, green: 0.1, blue: 0.1, alpha: 1))
            context.fill(CGRect(x: 20, y: 70, width: 8, height: 8))
        }
        return context.makeImage()!
    }

    func jpeg(_ image: CGImage, quality: Double) throws -> CGImage {
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        CGImageDestinationFinalize(destination)
        return try ImageLoader.load(data: data as Data).cgImage
    }

    @Test func ignoresRecompressionNoise() throws {
        let a = try jpeg(drawing(), quality: 0.5)
        let b = try jpeg(drawing(), quality: 0.9)
        #expect(ImageDiffer.compare(a, b, options: ImageDiffOptions(threshold: 0, ignoreNoise: false)).changedPixels > 500)
        #expect(ImageDiffer.compare(a, b).changedPixels == 0)
    }

    @Test func keepsRealChangesInCompressedImages() throws {
        let a = try jpeg(drawing(), quality: 0.5)
        let b = try jpeg(drawing(marker: true), quality: 0.9)
        let result = ImageDiffer.compare(a, b)
        let bounds = try #require(result.changedBounds)
        // The marker sits at x 20…28 and, from the top, y 18…26; JPEG blurs it by a pixel or two.
        #expect(bounds.insetBy(dx: -3, dy: -3).contains(CGRect(x: 20, y: 18, width: 8, height: 8)))
        #expect(CGRect(x: 14, y: 12, width: 20, height: 20).contains(bounds))
    }

    @Test func singleChangedPixelIsMarkedExactly() {
        var pixels = [UInt8](repeating: 255, count: 16 * 16 * 4)
        let a = ImageDiffer.makeImage(pixels, width: 16, height: 16)
        let i = (5 * 16 + 9) * 4
        pixels[i] = 0; pixels[i + 1] = 0; pixels[i + 2] = 0
        let b = ImageDiffer.makeImage(pixels, width: 16, height: 16)
        let result = ImageDiffer.compare(a, b)
        #expect(result.changedPixels == 1)
        #expect(result.changedBounds == CGRect(x: 9, y: 5, width: 1, height: 1))
    }
}
