import CoreGraphics
import SixPlusOneEngine

/// Where everything on the Nine Men's Morris board sits, measured from screens 37 to 40.
///
/// The board is square. The three squares lie on a grid six cells across, with a margin of
/// slate around the outer one. Points are numbered as the engine numbers them.
struct MorrisGeometry: Equatable {
    static let ratio: CGFloat = 1

    /// Slate between the edge of the board and the outer square, in cells.
    static let margin: CGFloat = 0.58
    /// A piece's width, in cells.
    static let pieceSize: CGFloat = 0.67
    /// An empty point's dot, in cells.
    static let dotSize: CGFloat = 0.22
    /// The ring round a point a piece may move to, in cells.
    static let targetSize: CGFloat = 0.52
    /// The lines, in cells.
    static let lineWidth: CGFloat = 0.045
    /// The cells along one side of the board, margin included.
    static let span: CGFloat = 6 + 2 * margin

    /// One cell, in points: the gap between neighbouring points on the inner square.
    let cell: CGFloat

    /// The largest board that fits in `size`.
    init(fitting size: CGSize) {
        cell = max(0, min(size.width, size.height) / Self.span)
    }

    var side: CGFloat { Self.span * cell }
    var size: CGSize { CGSize(width: side, height: side) }
    var cornerRadius: CGFloat { cell * 0.07 }

    /// The grid the outer square sits on, six cells across.
    var grid: CGRect {
        CGRect(x: Self.margin * cell, y: Self.margin * cell, width: 6 * cell, height: 6 * cell)
    }

    func center(of point: Int) -> CGPoint {
        CGPoint(x: grid.minX + CGFloat(NineMensMorris.column(of: point)) * cell,
                y: grid.minY + CGFloat(NineMensMorris.row(of: point)) * cell)
    }

    /// The square of board a tap at a point may land on, one cell across, round a point.
    func tapArea(of point: Int) -> CGRect {
        let middle = center(of: point)
        return CGRect(x: middle.x - cell / 2, y: middle.y - cell / 2, width: cell, height: cell)
    }

    /// The point whose tap area holds `location`, if any.
    func point(at location: CGPoint) -> Int? {
        guard cell > 0 else { return nil }
        return (0 ..< NineMensMorris.pointCount).first { tapArea(of: $0).contains(location) }
    }

    /// What a point is called aloud, such as "Outer top left".
    static func name(of point: Int) -> String {
        let rings = ["Outer", "Middle", "Inner"]
        let places = ["top left", "top", "top right", "right", "bottom right", "bottom", "bottom left", "left"]
        return "\(rings[point / 8]) \(places[point % 8])"
    }

    /// The straight lines to draw: the three squares and the four joins between them.
    var lines: [(from: CGPoint, to: CGPoint)] {
        var result: [(CGPoint, CGPoint)] = []
        for ring in 0 ..< 3 {
            let corners = [0, 2, 4, 6].map { center(of: ring * 8 + $0) }
            for index in 0 ..< 4 { result.append((corners[index], corners[(index + 1) % 4])) }
        }
        for place in stride(from: 1, to: 8, by: 2) {
            result.append((center(of: place), center(of: 16 + place)))
        }
        return result
    }
}
