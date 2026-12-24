import SwiftUI

/// Where the board and the two players go in the space a game has.
struct GameLayout: Equatable {
    /// The board lies along the space's longest side.
    let isVertical: Bool
    /// Players at the left and right, turned a quarter, instead of top and bottom.
    let playersAtSides: Bool
    /// iPad and the open iPhone Duo: Apple's regular size class both ways.
    let isLarge: Bool

    init(space: CGSize, isLarge: Bool, playersSitAtLongSides: Bool, isTable: Bool) {
        isVertical = space.height >= space.width
        playersAtSides = isTable && playersSitAtLongSides && isVertical
        self.isLarge = isLarge
    }

    var nameSize: CGFloat { isLarge ? 40 : 30 }
    var textSize: CGFloat { isLarge ? 18 : 15 }
    var linkSize: CGFloat { isLarge ? 18 : 16 }
    var margin: CGFloat { isLarge ? 48 : 24 }
    /// Between the board and the edges of the space.
    var boardMargin: CGFloat { isLarge ? 32 : 16 }
    /// The width a turned panel takes at the side.
    var sidePanelWidth: CGFloat { isLarge ? 110 : 64 }
}
