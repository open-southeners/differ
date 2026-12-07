import SwiftUI

/// The usual grey checkerboard behind images, so transparency is visible.
struct Checkerboard: View {
    var square: CGFloat = 8

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.5).opacity(0.12)))
            let columns = Int(size.width / square) + 1
            let rows = Int(size.height / square) + 1
            var path = Path()
            for row in 0 ..< rows {
                for column in 0 ..< columns where (row + column).isMultiple(of: 2) {
                    path.addRect(CGRect(x: CGFloat(column) * square, y: CGFloat(row) * square, width: square, height: square))
                }
            }
            context.fill(path, with: .color(Color(white: 0.5).opacity(0.22)))
        }
        .accessibilityHidden(true)
    }
}
