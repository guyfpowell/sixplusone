import CoreGraphics
import SixPlusOneEngine

/// Where everything on the Draughts board sits, measured from screens 41 to 45.
///
/// The board is square: eight cells across with a thin margin of walnut around the grid.
/// A square is numbered along the rows from the top left, as the engine numbers it. When
/// black sits at the far end the board turns round, so that each player's pieces start
/// nearest them.
struct DraughtsGeometry: Equatable {
    static let ratio: CGFloat = 1

    /// Walnut between the edge of the board and the grid, in cells.
    static let margin: CGFloat = 0.05
    /// A piece's width, in cells.
    static let pieceSize: CGFloat = 0.78
    /// How far the lower piece of a king shows beneath the upper one, in cells.
    static let kingStep: CGFloat = 0.09
    /// The cells along one side of the board, margin included.
    static let span = CGFloat(Draughts.size) + 2 * margin

    /// One cell, in points.
    let cell: CGFloat
    /// Black sits at the far end, so the board is turned round.
    let isTurned: Bool

    /// The largest board that fits in `size`.
    init(fitting size: CGSize, isTurned: Bool = false) {
        cell = max(0, min(size.width, size.height) / Self.span)
        self.isTurned = isTurned
    }

    var side: CGFloat { Self.span * cell }
    var size: CGSize { CGSize(width: side, height: side) }
    var cornerRadius: CGFloat { cell * 0.06 }

    /// The eight by eight grid.
    var grid: CGRect {
        CGRect(x: Self.margin * cell, y: Self.margin * cell,
               width: CGFloat(Draughts.size) * cell, height: CGFloat(Draughts.size) * cell)
    }

    /// The row and column a square is drawn at, which differ from the engine's when turned.
    func place(of square: Int) -> (row: Int, column: Int) {
        let row = Draughts.row(of: square)
        let column = Draughts.column(of: square)
        return isTurned ? (Draughts.size - 1 - row, Draughts.size - 1 - column) : (row, column)
    }

    func rect(of square: Int) -> CGRect {
        let place = place(of: square)
        return CGRect(x: grid.minX + CGFloat(place.column) * cell,
                      y: grid.minY + CGFloat(place.row) * cell, width: cell, height: cell)
    }

    func center(of square: Int) -> CGPoint {
        let rect = rect(of: square)
        return CGPoint(x: rect.midX, y: rect.midY)
    }

    /// The square under a point, if it is on the grid.
    func square(at point: CGPoint) -> Int? {
        guard cell > 0, grid.contains(point) else { return nil }
        let column = min(Draughts.size - 1, Int((point.x - grid.minX) / cell))
        let row = min(Draughts.size - 1, Int((point.y - grid.minY) / cell))
        return isTurned
            ? Draughts.square(row: Draughts.size - 1 - row, column: Draughts.size - 1 - column)
            : Draughts.square(row: row, column: column)
    }

    /// What a square is called aloud, such as "Row 3, column 4", counted from black's side.
    static func name(of square: Int) -> String {
        "Row \(Draughts.size - Draughts.row(of: square)), column \(Draughts.column(of: square) + 1)"
    }
}
