/// Neighbourhood measures for telling real changes from compression noise, computed three rows at a time
/// so memory stays small for large images.
///
/// For each pixel it gives the colour difference of the 3×3-averaged images and the edge contrast both images
/// share around it. Rows and columns past the border repeat the edge pixel.
struct NoiseField {
    private let old: UnsafeBufferPointer<UInt8>
    private let new: UnsafeBufferPointer<UInt8>
    private let width: Int
    private let height: Int
    /// Horizontal 3-pixel sums of the RGBA difference, 4 floats per pixel, one slot per row (row % 3).
    private var sums: [Float]
    /// Horizontal 3-pixel maximum of each image's local contrast, one slot per row.
    private var edgesOld: [Float]
    private var edgesNew: [Float]
    /// The last row filled in.
    private var filled = -1

    // Scratch for one row.
    private var rowDiff: [Float]
    private var rowEdgeOld: [Float]
    private var rowEdgeNew: [Float]

    init(old: UnsafeBufferPointer<UInt8>, new: UnsafeBufferPointer<UInt8>, width: Int, height: Int) {
        self.old = old
        self.new = new
        self.width = width
        self.height = height
        sums = [Float](repeating: 0, count: 3 * width * 4)
        edgesOld = [Float](repeating: 0, count: 3 * width)
        edgesNew = [Float](repeating: 0, count: 3 * width)
        rowDiff = [Float](repeating: 0, count: width * 4)
        rowEdgeOld = [Float](repeating: 0, count: width)
        rowEdgeNew = [Float](repeating: 0, count: width)
    }

    /// Makes rows `y - 1 … y + 1` available; call with increasing `y`.
    mutating func prepare(row y: Int) {
        let needed = min(y + 1, height - 1)
        while filled < needed {
            filled += 1
            fill(row: filled)
        }
    }

    /// Perceptual difference between the two images averaged over the 3×3 block around (x, y), 0…1.
    func blurredDelta(x: Int, y: Int) -> Float {
        var r: Float = 0, g: Float = 0, b: Float = 0, a: Float = 0
        for dy in -1 ... 1 {
            let base = (slot(y + dy) * width + x) * 4
            r += sums[base]; g += sums[base + 1]; b += sums[base + 2]; a += sums[base + 3]
        }
        return ImageDiffer.colorDelta(dr: r / 9, dg: g / 9, db: b / 9, da: a / 9)
    }

    /// The strongest neighbouring-pixel contrast within the 3×3 block, taking the weaker of both images, 0…1.
    /// High only where both images have a sharp edge, which is where compression noise gathers.
    func sharedEdge(x: Int, y: Int) -> Float {
        var oldEdge: Float = 0, newEdge: Float = 0
        for dy in -1 ... 1 {
            let index = slot(y + dy) * width + x
            oldEdge = max(oldEdge, edgesOld[index])
            newEdge = max(newEdge, edgesNew[index])
        }
        return min(oldEdge, newEdge) / 255
    }

    private func slot(_ y: Int) -> Int {
        min(max(y, 0), height - 1) % 3
    }

    private mutating func fill(row y: Int) {
        let rowStart = y * width * 4
        let nextStart = min(y + 1, height - 1) * width * 4
        for x in 0 ..< width {
            let i = rowStart + x * 4
            let da = Float(old[i + 3]) - Float(new[i + 3])
            rowDiff[x * 4] = Float(old[i]) - Float(new[i]) - da
            rowDiff[x * 4 + 1] = Float(old[i + 1]) - Float(new[i + 1]) - da
            rowDiff[x * 4 + 2] = Float(old[i + 2]) - Float(new[i + 2]) - da
            rowDiff[x * 4 + 3] = da
            // Contrast with the right and lower neighbours.
            let right = min(x + 1, width - 1) * 4
            rowEdgeOld[x] = max(
                abs(Self.luma(old, rowStart + right) - Self.luma(old, i)),
                abs(Self.luma(old, nextStart + x * 4) - Self.luma(old, i))
            )
            rowEdgeNew[x] = max(
                abs(Self.luma(new, rowStart + right) - Self.luma(new, i)),
                abs(Self.luma(new, nextStart + x * 4) - Self.luma(new, i))
            )
        }
        let s = (y % 3) * width
        for x in 0 ..< width {
            let left = max(x - 1, 0), right = min(x + 1, width - 1)
            for c in 0 ..< 4 {
                sums[(s + x) * 4 + c] = rowDiff[left * 4 + c] + rowDiff[x * 4 + c] + rowDiff[right * 4 + c]
            }
            edgesOld[s + x] = max(rowEdgeOld[left], rowEdgeOld[x], rowEdgeOld[right])
            edgesNew[s + x] = max(rowEdgeNew[left], rowEdgeNew[x], rowEdgeNew[right])
        }
    }

    /// Luma of the pixel at byte offset `i`, composited over white, 0…255.
    @inline(__always)
    private static func luma(_ p: UnsafeBufferPointer<UInt8>, _ i: Int) -> Float {
        let white = 255 - Float(p[i + 3])
        return (Float(p[i]) + white) * 0.299 + (Float(p[i + 1]) + white) * 0.587 + (Float(p[i + 2]) + white) * 0.114
    }
}
