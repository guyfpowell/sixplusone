import SixPlusOneEngine
import SwiftUI

struct EditionInfo: Hashable, Identifiable {
    let number: Int
    let name: String
    let material: BoardMaterial

    var id: Int { number }
    var title: String { "No.\(number) \(name)" }

    /// All seven, in order. No.6 is called Checkers in the US.
    static func all(region: Locale.Region? = Locale.current.region) -> [EditionInfo] {
        [
            EditionInfo(number: 1, name: "Four in a Row", material: .enamel),
            EditionInfo(number: 2, name: "Dots and Boxes", material: .paper),
            EditionInfo(number: 3, name: "Mancala", material: .brass),
            EditionInfo(number: 4, name: "Reversi", material: .baize),
            EditionInfo(number: 5, name: "Nine Men’s Morris", material: .slate),
            EditionInfo(number: 6, name: region == .unitedStates ? "Checkers" : "Draughts", material: .walnut),
            EditionInfo(number: 7, name: "Hex", material: .basalt),
        ]
    }
}

/// What a board view is given to draw and to play on.
struct BoardContext<Rules: SixPlusOneEngine.Game> {
    let state: Rules.State
    /// The move just made, to be ringed.
    let lastMove: Rules.Move?
    /// False while the computer thinks and once the game is over.
    let isInteractive: Bool
    /// The board's long side runs up and down the screen.
    let isVertical: Bool
    /// Where black sits, so that a board can face its pieces the right way.
    let blackSeat: Seat
    /// Plays a whole turn. A board may build it up over several taps.
    let play: (Rules.Move) -> Void
}

/// One edition: its rules, its board and its words. Each arrives in Steps 1 to 7.
protocol GameEdition {
    associatedtype Rules: SixPlusOneEngine.Game
    associatedtype Board: View

    var info: EditionInfo { get }
    var rules: Rules { get }
    /// The board's long side divided by its short side.
    var boardRatio: CGFloat { get }
    /// In table mode, players sit beside the board's long sides, not at its ends (Mancala).
    var playersSitAtLongSides: Bool { get }

    /// The status line, such as "Box. Go again." Nil shows nothing.
    func status(for side: Side, in state: Rules.State) -> String?
    /// The line under a name, such as "14 discs".
    func detail(for side: Side, in state: Rules.State) -> String?
    /// Why a game was drawn, for the result.
    func drawReason(in state: Rules.State) -> String?

    @ViewBuilder func board(_ context: BoardContext<Rules>) -> Board
}

extension GameEdition {
    var boardRatio: CGFloat { 1 }
    var playersSitAtLongSides: Bool { false }

    func status(for side: Side, in state: Rules.State) -> String? {
        rules.outcome(of: state) == .ongoing && rules.sideToMove(in: state) == side ? "Your move." : nil
    }

    func detail(for side: Side, in state: Rules.State) -> String? { nil }
    func drawReason(in state: Rules.State) -> String? { nil }
}
