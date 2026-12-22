import CoreGraphics

/// Where the board and the two players go for a given screen.
struct GameLayout: Equatable {
    enum Size: Equatable {
        /// iPhone SE, iPhone, the open iPhone Duo and iPad.
        case compact, regular, unfolded, large
    }

    /// The board lies along the screen's longest side.
    let isVertical: Bool
    /// Players at the left and right, turned a quarter, instead of top and bottom.
    let playersAtSides: Bool
    let size: Size

    /// `screen` is the whole window in points.
    init(screen: CGSize, playersSitAtLongSides: Bool, isTable: Bool) {
        isVertical = screen.height >= screen.width
        playersAtSides = isTable && playersSitAtLongSides && isVertical
        let short = min(screen.width, screen.height)
        let long = max(screen.width, screen.height)
        size = short >= 700 ? .large
            : short >= 600 ? .unfolded
            : (short <= 375 || long <= 700) ? .compact : .regular
    }

    var nameSize: CGFloat { pick(26, 30, 30, 40) }
    var textSize: CGFloat { pick(14, 15, 15, 18) }
    var linkSize: CGFloat { pick(16, 16, 16, 16) }
    var margin: CGFloat { pick(20, 24, 48, 56) }
    var boardMargin: CGFloat { pick(16, 24, 48, 84) }
    /// The width a turned panel takes at the side.
    var sidePanelWidth: CGFloat { pick(56, 64, 72, 110) }

    // MARK: Where the lines of a panel sit, measured from the screens

    /// Where a panel is, which decides which way up it reads.
    enum Place {
        /// Below the board.
        case bottom
        /// Above the board, upright: pass mode and solo.
        case top
        /// Above the board, facing the player across the table.
        case turned
    }

    /// From one line of a panel to the next, baseline to baseline.
    var lineGap: CGFloat { pick(30, 31, 30, 33) }

    /// The baseline nearest the screen's edge: the controls below the board and
    /// across the table, the name in an upright top panel. Measured from the safe
    /// area, whose depth at that edge is `inset`.
    func edgeBaseline(_ place: Place, inset: CGFloat) -> CGFloat {
        let fromScreenEdge = switch place {
        case .bottom: pick(21, 63, 28, 48)
        case .turned: pick(30, 54, 32, 61)
        case .top: pick(49, 76, 58, 68)
        }
        return max(4, fromScreenEdge - inset)
    }

    /// Enough for both lines, held so the board never jumps.
    func panelHeight(_ place: Place, inset: CGFloat) -> CGFloat {
        edgeBaseline(place, inset: inset) + lineGap + nameSize
    }

    private func pick(_ compact: CGFloat, _ regular: CGFloat, _ unfolded: CGFloat, _ large: CGFloat) -> CGFloat {
        switch size {
        case .compact: compact
        case .regular: regular
        case .unfolded: unfolded
        case .large: large
        }
    }

    /// The largest board of the given proportions that fits.
    func boardSize(in space: CGSize, ratio: CGFloat) -> CGSize {
        let width = max(0, space.width)
        let height = max(0, space.height)
        let long = isVertical ? height : width
        let short = isVertical ? width : height
        let fitted = max(0, min(short, long / ratio))
        return isVertical
            ? CGSize(width: fitted, height: fitted * ratio)
            : CGSize(width: fitted * ratio, height: fitted)
    }
}
