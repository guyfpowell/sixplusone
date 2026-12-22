import CoreGraphics
import SixPlusOneEngine

/// Where everything on the Four in a Row board sits, measured from screens 24 to 26.
///
/// The board is described by two distances, in units of one cell: `along`, down the row of
/// seven columns, and `across`, from the outer edge of the base strip towards the open end
/// that pieces enter from. On iPhone the board is turned on its side, so across runs left to
/// right and the columns run top to bottom. Wide screens stand it upright, with the strip below.
struct FourInARowGeometry: Equatable {
    // The board in cells.
    static let alongLength: CGFloat = 7.625
    static let acrossLength: CGFloat = 6.665
    /// The board's long side divided by its short side.
    static let ratio = alongLength / acrossLength

    private static let faceAlong: ClosedRange<CGFloat> = 0.135 ... 7.49
    private static let faceAcross: ClosedRange<CGFloat> = 0.31 ... 6.665
    private static let stripThickness: CGFloat = 0.43
    /// Between the edge of the face and the first hole.
    private static let margin: CGFloat = 0.18
    static let pieceSize: CGFloat = 0.86

    let isVertical: Bool
    /// One cell, in points.
    let cell: CGFloat

    /// The largest board that fits in `size`.
    init(fitting size: CGSize, isVertical: Bool) {
        self.isVertical = isVertical
        let (along, across) = isVertical ? (size.height, size.width) : (size.width, size.height)
        cell = max(0, min(along / Self.alongLength, across / Self.acrossLength))
    }

    var size: CGSize {
        let along = Self.alongLength * cell
        let across = Self.acrossLength * cell
        return isVertical ? CGSize(width: across, height: along) : CGSize(width: along, height: across)
    }

    func point(along: CGFloat, across: CGFloat) -> CGPoint {
        isVertical
            ? CGPoint(x: across * cell, y: along * cell)
            : CGPoint(x: along * cell, y: (Self.acrossLength - across) * cell)
    }

    private func rect(along: ClosedRange<CGFloat>, across: ClosedRange<CGFloat>) -> CGRect {
        let a = point(along: along.lowerBound, across: across.lowerBound)
        let b = point(along: along.upperBound, across: across.upperBound)
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    /// The board itself.
    var face: CGRect { rect(along: Self.faceAlong, across: Self.faceAcross) }

    /// The full-height strip the pieces fall towards.
    var strip: CGRect { rect(along: 0 ... Self.alongLength, across: 0 ... Self.stripThickness) }

    /// The middle of a hole. Row 0 is against the strip.
    func center(column: Int, row: Int) -> CGPoint {
        point(along: Self.faceAlong.lowerBound + Self.margin + 0.5 + CGFloat(column),
              across: Self.faceAcross.lowerBound + Self.margin + 0.5 + CGFloat(row))
    }

    /// Everything a tap in a column may land on: the column's full width of board.
    func tapArea(column: Int) -> CGRect {
        let start = Self.faceAlong.lowerBound + Self.margin + CGFloat(column)
        return rect(along: start ... start + 1, across: 0 ... Self.acrossLength)
    }

    /// The column under a point, if any.
    func column(at point: CGPoint) -> Int? {
        (0 ..< FourInARow.columns).first { tapArea(column: $0).contains(point) }
    }

    /// How far above its place a piece starts its fall, in the direction away from the strip.
    func dropOffset(row: Int) -> CGSize {
        let entry = Self.acrossLength + 0.5
        let distance = (entry - (Self.faceAcross.lowerBound + Self.margin + 0.5 + CGFloat(row))) * cell
        return isVertical ? CGSize(width: distance, height: 0) : CGSize(width: 0, height: -distance)
    }
}
