import CoreGraphics
import SixPlusOneEngine

/// Where everything on the Reversi board sits, measured from screens 33 to 36.
///
/// The board is square: eight cells across, with a margin of baize around the grid. A
/// square is numbered along the rows from the top left, as the engine numbers it.
struct ReversiGeometry: Equatable {
    static let ratio: CGFloat = 1

    /// Baize between the edge of the board and the grid, in cells.
    static let margin: CGFloat = 0.26
    /// A disc's width, in cells.
    static let discSize: CGFloat = 0.79
    /// A legal-move dot's width, in cells.
    static let dotSize: CGFloat = 0.24
    /// The cells along one side of the board, margin included.
    static let span = CGFloat(Reversi.size) + 2 * margin

    /// One cell, in points.
    let cell: CGFloat

    /// The largest board that fits in `size`.
    init(fitting size: CGSize) {
        cell = max(0, min(size.width, size.height) / Self.span)
    }

    var side: CGFloat { Self.span * cell }
    var size: CGSize { CGSize(width: side, height: side) }
    var cornerRadius: CGFloat { cell * 0.08 }

    /// The eight by eight grid.
    var grid: CGRect {
        CGRect(x: Self.margin * cell, y: Self.margin * cell,
               width: CGFloat(Reversi.size) * cell, height: CGFloat(Reversi.size) * cell)
    }

    func rect(of square: Int) -> CGRect {
        CGRect(x: grid.minX + CGFloat(Reversi.column(of: square)) * cell,
               y: grid.minY + CGFloat(Reversi.row(of: square)) * cell,
               width: cell, height: cell)
    }

    func center(of square: Int) -> CGPoint {
        let rect = rect(of: square)
        return CGPoint(x: rect.midX, y: rect.midY)
    }

    /// The square under a point, if it is on the grid.
    func square(at point: CGPoint) -> Int? {
        guard cell > 0, grid.contains(point) else { return nil }
        let column = min(Reversi.size - 1, Int((point.x - grid.minX) / cell))
        let row = min(Reversi.size - 1, Int((point.y - grid.minY) / cell))
        return Reversi.square(row: row, column: column)
    }

    /// What a square is called aloud, such as "Row 3, column 4".
    static func name(of square: Int) -> String {
        "Row \(Reversi.row(of: square) + 1), column \(Reversi.column(of: square) + 1)"
    }
}
