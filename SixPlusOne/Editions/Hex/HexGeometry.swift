import CoreGraphics
import SixPlusOneEngine
import SwiftUI

/// Where everything on the Hex board sits, measured from screens 46 to 49, 67, 68 and 70.
///
/// The board is a parallelogram of 9 by 9 hexagons. Standing up (a phone held upright) the
/// hexagons have flat tops, white's edges are the vertical sides and black's slope down
/// to the right. Lying down they have pointed tops, black's edges are the horizontal sides
/// and white's slope. The cells and their numbers are the same either way.
///
/// Positions are worked out in row and column, which need not be whole numbers, so that the
/// edge bars and the outline sit exactly where the cells do.
struct HexGeometry: Equatable {
    /// The board's long side divided by its short side.
    static let ratio: CGFloat = 3.0.squareRoot()
    /// Board beyond the first and last cell, in rows and columns.
    static let margin: CGFloat = 0.95
    /// How far out the edge bars lie, in rows or columns: between the cells and the outline.
    static let barOffset: CGFloat = 0.8
    /// A stone's width, in a hexagon's width across the flats.
    static let stoneSize: CGFloat = 0.8
    /// Rows or columns across, margin included.
    static let span = CGFloat(Hex.size - 1) + 2 * margin

    private static let root3: CGFloat = 3.0.squareRoot()

    let isVertical: Bool
    /// A hexagon's radius, corner to centre, in points.
    let radius: CGFloat

    /// The largest board that fits in `size`. Standing up, the long side is the height.
    init(fitting size: CGSize, isVertical: Bool) {
        self.isVertical = isVertical
        // Short side: 1.5 radii for each row or column of the span. Long side: root 3 times that.
        let (shortSpace, longSpace) = isVertical ? (size.width, size.height) : (size.height, size.width)
        radius = max(0, min(shortSpace, longSpace / Self.ratio) / (1.5 * Self.span))
    }

    /// A hexagon's width across the flats: the most a stone or a finger can have.
    var flats: CGFloat { Self.root3 * radius }

    var size: CGSize {
        let short = 1.5 * Self.span * radius
        return isVertical ? CGSize(width: short, height: short * Self.ratio)
            : CGSize(width: short * Self.ratio, height: short)
    }

    var cornerRadius: CGFloat { radius * 0.12 }

    // MARK: - Positions

    /// Where a row and column fall, which may be beyond the cells for the edge bars.
    func point(row: CGFloat, column: CGFloat) -> CGPoint {
        let m = Self.margin
        if isVertical {
            return CGPoint(x: radius * 1.5 * (column + m),
                           y: radius * Self.root3 * (row + column / 2 + 1.5 * m))
        }
        return CGPoint(x: radius * Self.root3 * (column + row / 2 + 1.5 * m),
                       y: radius * 1.5 * (row + m))
    }

    func center(of cell: Int) -> CGPoint {
        point(row: CGFloat(Hex.row(of: cell)), column: CGFloat(Hex.column(of: cell)))
    }

    /// The hexagon of a cell, a hair smaller so that the lines between cells show.
    func hexagon(of cell: Int, inset: CGFloat = 0) -> Path {
        let centre = center(of: cell)
        let r = radius - inset
        var path = Path()
        for corner in 0 ..< 6 {
            let radians = Self.angle(ofCorner: corner, isVertical: isVertical)
            let point = CGPoint(x: centre.x + r * cos(radians), y: centre.y + r * sin(radians))
            if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    /// Flat tops have a corner at 0 degrees, pointed tops at 30.
    static func angle(ofCorner corner: Int, isVertical: Bool) -> CGFloat {
        ((isVertical ? 0 : 30) + CGFloat(corner) * 60) * .pi / 180
    }

    /// Every cell's hexagon in one path.
    func hexagons(inset: CGFloat = 0) -> Path {
        var path = Path()
        for cell in 0 ..< Hex.cellCount { path.addPath(hexagon(of: cell, inset: inset)) }
        return path
    }

    /// The cell under a point, if it is over one: the nearest centre, which is the hexagon
    /// the point is in, if that is no further than a corner.
    func cell(at point: CGPoint) -> Int? {
        guard radius > 0 else { return nil }
        var best: (cell: Int, distance: CGFloat)?
        for cell in 0 ..< Hex.cellCount {
            let centre = center(of: cell)
            let distance = hypot(point.x - centre.x, point.y - centre.y)
            if distance < (best?.distance ?? .infinity) { best = (cell, distance) }
        }
        guard let best, best.distance <= radius else { return nil }
        return best.cell
    }

    // MARK: - The board's outline and edges

    /// The four corners of the board, clockwise from the top left.
    var corners: [CGPoint] {
        let low = -Self.margin
        let high = CGFloat(Hex.size - 1) + Self.margin
        // In row and column: the acute corner first, going round.
        return [point(row: low, column: low), point(row: low, column: high),
                point(row: high, column: high), point(row: high, column: low)]
    }

    /// Where an edge bar lies, from one end to the other, in the margin.
    /// `side` is `.black` for the top and bottom edges and `.white` for left and right.
    func edge(of side: Side, far: Bool) -> (from: CGPoint, to: CGPoint) {
        let inner = -Self.barOffset
        let outer = CGFloat(Hex.size - 1) + Self.barOffset
        let along: (CGFloat, CGFloat) = (-0.3, CGFloat(Hex.size - 1) + 0.3)
        let across = far ? outer : inner
        return side == .black
            ? (point(row: across, column: along.0), point(row: across, column: along.1))
            : (point(row: along.0, column: across), point(row: along.1, column: across))
    }

    /// What a cell is called aloud, counting from the top left, such as "Row 3, column 4".
    static func name(of cell: Int) -> String {
        "Row \(Hex.row(of: cell) + 1), column \(Hex.column(of: cell) + 1)"
    }
}

/// The board's outline: a parallelogram, with its sides moved in for a border.
struct HexOutline: InsettableShape {
    var isVertical: Bool
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        // The geometry that fills this rectangle exactly.
        let geometry = HexGeometry(fitting: rect.size, isVertical: isVertical)
        let origin = CGPoint(x: rect.midX - geometry.size.width / 2, y: rect.midY - geometry.size.height / 2)
        var corners = geometry.corners.map { CGPoint(x: $0.x + origin.x, y: $0.y + origin.y) }
        if inset != 0 { corners = Self.inset(corners, by: inset) }
        var path = Path()
        path.addLines(corners)
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> HexOutline {
        HexOutline(isVertical: isVertical, inset: inset + amount)
    }

    /// A convex polygon with every side moved `amount` inwards.
    static func inset(_ points: [CGPoint], by amount: CGFloat) -> [CGPoint] {
        let count = points.count
        // Which way is in: the polygon's winding. Clockwise on the screen is positive.
        var area: CGFloat = 0
        for index in 0 ..< count {
            let (a, b) = (points[index], points[(index + 1) % count])
            area += a.x * b.y - b.x * a.y
        }
        let direction: CGFloat = area > 0 ? 1 : -1

        // Each side as a point and a direction, moved inwards.
        let lines: [(point: CGPoint, dx: CGFloat, dy: CGFloat)] = (0 ..< count).map { index in
            let (a, b) = (points[index], points[(index + 1) % count])
            let length = hypot(b.x - a.x, b.y - a.y)
            let (dx, dy) = ((b.x - a.x) / length, (b.y - a.y) / length)
            // Going clockwise on the screen, in is to the right of the way you face.
            let (nx, ny) = (-dy * direction, dx * direction)
            return (CGPoint(x: a.x + nx * amount, y: a.y + ny * amount), dx, dy)
        }
        return (0 ..< count).map { index in
            let previous = lines[(index + count - 1) % count]
            let next = lines[index]
            let cross = previous.dx * next.dy - previous.dy * next.dx
            guard abs(cross) > 1e-9 else { return next.point }
            let t = ((next.point.x - previous.point.x) * next.dy - (next.point.y - previous.point.y) * next.dx) / cross
            return CGPoint(x: previous.point.x + previous.dx * t, y: previous.point.y + previous.dy * t)
        }
    }
}

/// A hexagon in a rectangle, for tap areas.
struct HexagonShape: Shape {
    var isVertical: Bool

    func path(in rect: CGRect) -> Path {
        let r = isVertical ? rect.width / 2 : rect.height / 2
        var path = Path()
        for corner in 0 ..< 6 {
            let angle = HexGeometry.angle(ofCorner: corner, isVertical: isVertical)
            let point = CGPoint(x: rect.midX + r * cos(angle), y: rect.midY + r * sin(angle))
            if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}
