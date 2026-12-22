import CoreGraphics
import SixPlusOneEngine

/// Where everything on the Dots and Boxes board sits, measured from screens 27 and 28.
///
/// The board is square. Distances are in units of the gap between two dots, `spacing`.
struct DotsAndBoxesGeometry: Equatable {
    /// From the paper's edge to the nearest dot, in gaps.
    static let margin: CGFloat = 0.36
    /// The paper's side in gaps: five gaps between six dots, and a margin at each end.
    static let sideLength = CGFloat(DotsAndBoxes.size) + 2 * margin

    /// One gap between dots, in points.
    let spacing: CGFloat

    /// The largest board that fits in `size`.
    init(fitting size: CGSize) {
        spacing = max(0, min(size.width, size.height) / Self.sideLength)
    }

    var side: CGFloat { spacing * Self.sideLength }
    var size: CGSize { CGSize(width: side, height: side) }

    var dotDiameter: CGFloat { spacing * 0.13 }
    var lineWidth: CGFloat { spacing * 0.07 }
    /// The last line drawn is heavier.
    var lastLineWidth: CGFloat { spacing * 0.125 }

    func dot(row: Int, column: Int) -> CGPoint {
        CGPoint(x: (Self.margin + CGFloat(column)) * spacing, y: (Self.margin + CGFloat(row)) * spacing)
    }

    func ends(of line: Int) -> (from: CGPoint, to: CGPoint) {
        let ends = DotsAndBoxes.ends(of: line)
        return (dot(row: ends.from.row, column: ends.from.column), dot(row: ends.to.row, column: ends.to.column))
    }

    func midpoint(of line: Int) -> CGPoint {
        let ends = ends(of: line)
        return CGPoint(x: (ends.from.x + ends.to.x) / 2, y: (ends.from.y + ends.to.y) / 2)
    }

    /// The box's square, between its four dots.
    func box(_ box: Int) -> CGRect {
        let origin = dot(row: box / DotsAndBoxes.size, column: box % DotsAndBoxes.size)
        return CGRect(x: origin.x, y: origin.y, width: spacing, height: spacing)
    }

    /// The line a tap at `point` means: the one whose middle is nearest, so every
    /// spot between the dots belongs to one line. Nil if the tap is off the board.
    func line(at point: CGPoint) -> Int? {
        var best: (line: Int, distance: CGFloat)?
        for line in 0 ..< DotsAndBoxes.lineCount {
            let middle = midpoint(of: line)
            let distance = hypot(point.x - middle.x, point.y - middle.y)
            if best == nil || distance < best!.distance { best = (line, distance) }
        }
        guard let best, best.distance <= spacing * 0.5 + Self.margin * spacing * 0.5 else { return nil }
        return best.line
    }
}
