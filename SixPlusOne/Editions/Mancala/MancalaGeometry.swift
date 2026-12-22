import CoreGraphics
import Foundation

/// Where everything sits on a Mancala board, measured from the screens.
///
/// The board is worked out standing up, narrow side across, and turned a quarter for a
/// screen held across. The near player's pits run up the right-hand column to a store at
/// the top; the far player's run down the left to a store at the bottom, so seeds travel
/// anticlockwise. All sizes are fractions of the board's width.
struct MancalaGeometry {
    /// The board's long side divided by its short side.
    static let ratio: CGFloat = 3.075

    let width: CGFloat
    var height: CGFloat { width * Self.ratio }
    var size: CGSize { CGSize(width: width, height: height) }

    /// Fits the largest board into `space`, standing up.
    init(fitting space: CGSize) {
        width = max(0, min(space.width, space.height / Self.ratio))
    }

    var cornerRadius: CGFloat { width * 0.035 }

    // MARK: Pits and stores

    var pitDiameter: CGFloat { width * 0.30 }
    private var firstRow: CGFloat { width * 0.68 }
    private var rowSpacing: CGFloat { width * 0.343 }
    private func columnX(isNear: Bool) -> CGFloat { width * (isNear ? 0.726 : 0.27) }

    /// The centre of a player's pit, 0 to 5 in the order seeds are sown.
    func pitCenter(isNear: Bool, pit: Int) -> CGPoint {
        let row = isNear ? 5 - pit : pit
        return CGPoint(x: columnX(isNear: isNear), y: firstRow + CGFloat(row) * rowSpacing)
    }

    var storeSize: CGSize { CGSize(width: width * 0.75, height: width * 0.376) }

    func storeCenter(isNear: Bool) -> CGPoint {
        CGPoint(x: width / 2, y: isNear ? width * 0.264 : height - width * 0.264)
    }

    /// Where a pit's count is printed, in the margin outside it.
    func pitLabelCenter(isNear: Bool, pit: Int) -> CGPoint {
        CGPoint(x: width * (isNear ? 0.945 : 0.055), y: pitCenter(isNear: isNear, pit: pit).y)
    }

    /// Where a store's count is printed, at the end of the store.
    func storeLabelCenter(isNear: Bool) -> CGPoint {
        CGPoint(x: width * (isNear ? 0.77 : 0.23), y: storeCenter(isNear: isNear).y)
    }

    /// The area a tap on a pit may land in: its whole cell, which is bigger than the pit.
    func pitCell(isNear: Bool, pit: Int) -> CGRect {
        let center = pitCenter(isNear: isNear, pit: pit)
        return CGRect(x: isNear ? width / 2 : 0, y: center.y - rowSpacing / 2, width: width / 2, height: rowSpacing)
    }

    /// The pit under a point, if any.
    func pit(at point: CGPoint) -> (isNear: Bool, pit: Int)? {
        let isNear = point.x >= width / 2
        let row = Int(floor((point.y - (firstRow - rowSpacing / 2)) / rowSpacing))
        guard (0..<6).contains(row), point.x >= 0, point.x <= width else { return nil }
        return (isNear, isNear ? 5 - row : row)
    }

    // MARK: Seeds

    private static let goldenAngle = 2.399_963_229_728_653

    /// How big the seeds are and where they lie, from the middle of a pit, when it holds `count`.
    /// Seed `k` has the same direction whatever the count, so seeds do not jump about as more arrive.
    func pitSeeds(_ count: Int) -> (diameter: CGFloat, offsets: [CGSize]) {
        guard count > 0 else { return (0, []) }
        let pit = pitDiameter
        // Shrink the seeds only when the pit is getting full.
        let crowded = 0.43 * pit / (0.62 * CGFloat(max(count, 1)).squareRoot() + 0.5)
        let diameter = min(0.19 * pit, crowded)
        let step = 0.62 * diameter
        let offsets = (0..<count).map { k -> CGSize in
            let radius = step * (CGFloat(k) + 0.4).squareRoot()
            let angle = CGFloat(k) * CGFloat(Self.goldenAngle)
            return CGSize(width: radius * cos(angle), height: radius * sin(angle))
        }
        return (diameter, offsets)
    }

    /// Where seeds lie in a store: rows of four, or more and smaller when it fills up.
    func storeSeeds(_ count: Int, isNear: Bool) -> (diameter: CGFloat, points: [CGPoint]) {
        guard count > 0 else { return (0, []) }
        let center = storeCenter(isNear: isNear)
        let centerX = width * (isNear ? 0.46 : 0.54)
        let regionWidth = width * 0.34
        let regionHeight = width * 0.30
        var spacing = width * 0.075
        var columns = max(1, Int(regionWidth / spacing + 0.001))
        while spacing > width * 0.02 {
            columns = max(1, Int(regionWidth / spacing + 0.001))
            let rows = (count + columns - 1) / columns
            if CGFloat(rows) * spacing <= regionHeight { break }
            spacing -= width * 0.005
        }
        let rows = (count + columns - 1) / columns
        let left = centerX - CGFloat(columns - 1) * spacing / 2
        let top = center.y - CGFloat(rows - 1) * spacing / 2
        let points = (0..<count).map { k in
            CGPoint(x: left + CGFloat(k % columns) * spacing, y: top + CGFloat(k / columns) * spacing)
        }
        return (spacing * 0.78, points)
    }
}
