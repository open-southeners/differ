import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import DifferKit

@Suite("Image metadata")
struct ImageMetadataTests {
    /// A small JPEG carrying the given EXIF and TIFF properties.
    func jpeg(width: Int = 8, exif: [CFString: Any], tiff: [CFString: Any] = [:]) -> Data {
        let pixels = [UInt8](repeating: 200, count: width * 8 * 4)
        let image = ImageDiffer.makeImage(pixels, width: width, height: 8)
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)!
        let properties: [CFString: Any] = [
            kCGImagePropertyExifDictionary: exif,
            kCGImagePropertyTIFFDictionary: tiff,
        ]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        CGImageDestinationFinalize(destination)
        return data as Data
    }

    @Test func listsOnlyDifferingValues() throws {
        let old = try ImageLoader.load(data: jpeg(
            exif: [kCGImagePropertyExifDateTimeOriginal: "2026:01:01 10:00:00", kCGImagePropertyExifUserComment: "same"],
            tiff: [kCGImagePropertyTIFFMake: "Camera A"]
        ))
        let new = try ImageLoader.load(data: jpeg(
            width: 10,
            exif: [kCGImagePropertyExifDateTimeOriginal: "2026:02:02 12:00:00", kCGImagePropertyExifUserComment: "same"],
            tiff: [kCGImagePropertyTIFFMake: "Camera A", kCGImagePropertyTIFFSoftware: "Differ"]
        ))
        let changes = ImageMetadata.changes(from: old.metadata, to: new.metadata)
        let byKey = Dictionary(uniqueKeysWithValues: changes.map { ("\($0.field.group)/\($0.field.key)", $0) })

        #expect(byKey["Exif/Date Time Original"]?.old == "2026:01:01 10:00:00")
        #expect(byKey["Exif/Date Time Original"]?.new == "2026:02:02 12:00:00")
        #expect(byKey["Image/Pixel Width"]?.old == "8")
        #expect(byKey["Image/Pixel Width"]?.new == "10")
        // Present on one side only.
        #expect(byKey["TIFF/Software"]?.old == nil)
        #expect(byKey["TIFF/Software"]?.new == "Differ")
        // Equal values are left out.
        #expect(byKey["TIFF/Make"] == nil)
        #expect(byKey["Exif/User Comment"] == nil)
        #expect(byKey["Image/Pixel Height"] == nil)
        // Image-level fields sort first.
        #expect(changes.first?.field.group == "Image")
    }

    @Test func identicalFilesHaveNoChanges() throws {
        let data = jpeg(exif: [kCGImagePropertyExifDateTimeOriginal: "2026:01:01 10:00:00"])
        let a = try ImageLoader.load(data: data)
        let b = try ImageLoader.load(data: data)
        #expect(ImageMetadata.changes(from: a.metadata, to: b.metadata).isEmpty)
    }

    @Test func humanizesKeys() {
        #expect(ImageMetadata.humanize("DateTimeOriginal") == "Date Time Original")
        #expect(ImageMetadata.humanize("DPIWidth") == "DPI Width")
        #expect(ImageMetadata.humanize("PixelXDimension") == "Pixel X Dimension")
        #expect(ImageMetadata.humanize("Model") == "Model")
    }
}
