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
    /// Two players share the device from opposite sides, so each should read their own way up.
    let isTable: Bool
    /// Where black sits, so that a board can face its pieces the right way.
    let blackSeat: Seat
    /// The letter that marks a side's claims, such as the A of Alex.
    let initial: (Side) -> String
    /// Plays a whole turn. A board may build it up over several taps.
    let play: (Rules.Move) -> Void
}

/// A move offered in words, as a button beside a player's name, rather than on the board:
/// "Take this stone" in Hex.
struct BoardOffer<Move> {
    let title: String
    let move: Move
}

/// The letters that mark each player's claims on a board.
enum Initials {
    /// A name's first letter. If both players share it, the first two letters of each.
    static func marks(_ black: String, _ white: String) -> (black: String, white: String) {
        func letters(_ name: String, _ count: Int) -> String {
            String(name.trimmingCharacters(in: .whitespaces).prefix(count)).capitalized
        }
        let count = letters(black, 1) == letters(white, 1) ? 2 : 1
        return (letters(black, count), letters(white, count))
    }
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
    /// How long a finished game is left on show before the result appears.
    var resultDelay: Duration { get }

    /// The status line, such as "Box. Go again." Nil shows nothing.
    func status(for side: Side, in state: Rules.State) -> String?
    /// The same, for a line that names the other player: "Sam has no move. Yours again."
    func status(for side: Side, in state: Rules.State, opponent: String) -> String?
    /// The line under a name, such as "14 discs".
    func detail(for side: Side, in state: Rules.State) -> String?
    /// Why a game was drawn, for the result.
    func drawReason(in state: Rules.State) -> String?
    /// A move `side` may make that is not made on the board, while it is their turn.
    func offer(for side: Side, in state: Rules.State) -> BoardOffer<Rules.Move>?

    @ViewBuilder func board(_ context: BoardContext<Rules>) -> Board
}

extension GameEdition {
    var boardRatio: CGFloat { 1 }
    var playersSitAtLongSides: Bool { false }
    var resultDelay: Duration { .seconds(1.2) }

    func status(for side: Side, in state: Rules.State) -> String? {
        rules.outcome(of: state) == .ongoing && rules.sideToMove(in: state) == side ? "Your move." : nil
    }

    func status(for side: Side, in state: Rules.State, opponent: String) -> String? {
        status(for: side, in: state)
    }

    func detail(for side: Side, in state: Rules.State) -> String? { nil }
    func drawReason(in state: Rules.State) -> String? { nil }
    func offer(for side: Side, in state: Rules.State) -> BoardOffer<Rules.Move>? { nil }
}
