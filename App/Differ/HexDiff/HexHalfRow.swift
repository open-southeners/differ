import DifferKit
import SwiftUI

/// One side of a hex row: offset, sixteen bytes in hex, and the same bytes as ASCII.
struct HexHalfRow: View {
    enum Side { case left, right }

    let row: HexRow
    let side: Side

    var body: some View {
        HStack(spacing: 14) {
            Text(offsetText)
                .foregroundStyle(.tertiary)
            Text(hexText)
            Text(asciiText)
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 11.5, design: .monospaced))
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 12)
        .padding(.vertical, 1)
    }

    private var offset: Int? { side == .left ? row.oldOffset : row.newOffset }

    private var offsetText: String {
        offset.map { String(format: "%08X", $0) } ?? String(repeating: " ", count: 8)
    }

    private func byte(_ cell: HexCell) -> UInt8? { side == .left ? cell.old : cell.new }

    private var highlight: Color { side == .left ? DiffColors.removedHighlight : DiffColors.addedHighlight }

    private var hexText: AttributedString {
        var text = AttributedString()
        for index in 0 ..< HexDiffer.bytesPerRow {
            if index > 0 { text += AttributedString(index == 8 ? "  " : " ") }
            guard index < row.cells.count else { text += AttributedString("  "); continue }
            let cell = row.cells[index]
            var piece = AttributedString(byte(cell).map { String(format: "%02X", $0) } ?? "  ")
            if cell.isChanged {
                piece.backgroundColor = byte(cell) == nil ? DiffColors.emptySide : highlight
            }
            text += piece
        }
        return text
    }

    private var asciiText: AttributedString {
        var text = AttributedString()
        for index in 0 ..< HexDiffer.bytesPerRow {
            guard index < row.cells.count else { text += AttributedString(" "); continue }
            let cell = row.cells[index]
            let character: String = byte(cell).map { (0x20 ... 0x7E).contains($0) ? String(UnicodeScalar($0)) : "·" } ?? " "
            var piece = AttributedString(character)
            if cell.isChanged, byte(cell) != nil { piece.backgroundColor = highlight }
            text += piece
        }
        return text
    }
}
