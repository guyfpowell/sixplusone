import SwiftUI

/// The rules of each edition, in the words of screens 17 to 23.
enum RulesText {
    struct Section: Equatable {
        let heading: String
        let body: String
    }

    static func sections(for edition: Int) -> [Section] {
        switch edition {
        case 1: fourInARow
        case 2: dotsAndBoxes
        case 3: mancala
        case 4: reversi
        case 5: nineMensMorris
        case 6: draughts
        case 7: hex
        default: []
        }
    }

    private static let fourInARow = [
        Section(heading: "The board", body: "Seven columns, six rows. Whoever moves first plays black."),
        Section(heading: "A turn", body: "Drop one piece into any column that isn't full. It falls to the lowest empty space."),
        Section(heading: "Winning", body: "The first player with four pieces in a line, across, up and down, or diagonally, wins."),
        Section(heading: "Draws", body: "If the board fills with no line of four, the game is drawn."),
    ]

    private static let dotsAndBoxes = [
        Section(heading: "The board", body: "Six by six dots, making 25 boxes."),
        Section(heading: "A turn", body: "Draw one line between two neighbouring dots, across or up and down."),
        Section(heading: "Boxes", body: "Draw the fourth side of a box and it is yours, marked with your initial. Then draw another line. One line can complete two boxes at once."),
        Section(heading: "Winning", body: "When every box is claimed, the player with more boxes wins. With 25 boxes, there are no draws."),
    ]

    private static let mancala = [
        Section(heading: "The board", body: "Six pits along your side, and your store at your right hand. Each pit starts with four seeds, 48 in all."),
        Section(heading: "A turn", body: "Pick up every seed in one of your pits and sow them one at a time into the pits that follow, anticlockwise: along your side, into your store, then along your opponent's side. Skip your opponent's store."),
        Section(heading: "Go again", body: "If your last seed lands in your store, you go again."),
        Section(heading: "Capturing", body: "If your last seed lands in an empty pit on your side, and the pit opposite has seeds, that seed and every seed opposite go into your store."),
        Section(heading: "The end", body: "When all six pits on one side are empty, the other player moves the seeds left on their side into their own store."),
        Section(heading: "Winning", body: "The player with more seeds in their store wins. 24 each is a draw."),
    ]

    private static let reversi = [
        Section(heading: "The board", body: "Eight by eight. Two black and two white discs start crossed in the centre. Whoever moves first plays black."),
        Section(heading: "A turn", body: "Place a disc so it traps one or more of your opponent's discs in a straight line, across, up and down, or diagonally, between it and another of your discs. Every trapped disc turns to your colour. Your legal moves show as small dots."),
        Section(heading: "Passing", body: "If you have no legal move, your turn passes. The game ends when neither player can move."),
        Section(heading: "Winning", body: "The player with more discs wins. Equal discs is a draw."),
    ]

    private static let nineMensMorris = [
        Section(heading: "The board", body: "Three squares, one inside the other, joined at the middle of each side, making 24 points. Whoever moves first plays black."),
        Section(heading: "Placing", body: "Each player has nine pieces. Take turns placing one on any empty point until all eighteen are down."),
        Section(heading: "Moving", body: "Then take turns moving a piece along a line to the next empty point. Down to three pieces, you can fly: move to any empty point."),
        Section(heading: "Mills", body: "Three of your pieces in a row along a line make a mill, and you take one of your opponent's pieces. Pieces in a mill can't be taken unless all of theirs are in mills. Two mills at once still takes one piece."),
        Section(heading: "Winning", body: "You win when your opponent is down to two pieces, or has no move on their turn."),
        Section(heading: "Draws", body: "If each player makes 50 moves without a mill, the game is drawn."),
    ]

    private static let draughts = [
        Section(heading: "The board", body: "The dark squares of an eight by eight board. Each player starts with 12 pieces on the three rows nearest them. Whoever moves first plays black."),
        Section(heading: "Moving", body: "A piece moves one square diagonally forward onto an empty square."),
        Section(heading: "Capturing", body: "Jump diagonally forward over an opponent's piece onto the empty square beyond, and take it. If you can capture, you must, but you can choose which. If another capture follows, keep jumping in the same turn."),
        Section(heading: "Kings", body: "A piece that reaches the far row is crowned. Kings move and capture forwards and backwards. Being crowned ends the turn."),
        Section(heading: "Winning", body: "You win when your opponent has no pieces left, or no legal move."),
        Section(heading: "Draws", body: "If each player makes 40 moves without a capture or a crowning, the game is drawn."),
    ]

    private static let hex = [
        Section(heading: "The board", body: "Nine by nine hexagons in a diamond. Black joins the top and bottom edges, white joins the left and right. Whoever moves first plays black."),
        Section(heading: "A turn", body: "Place one stone on any empty cell."),
        Section(heading: "The swap", body: "After black's first stone, white can take it instead of playing. It turns white, moves to the matching cell across the board's diagonal, and black plays next."),
        Section(heading: "Winning", body: "The first player to join their two edges with an unbroken chain wins. Hex is never drawn."),
    ]
}

/// A full page of rules, as on screens 17 to 23.
struct RulesPage: View {
    let edition: EditionInfo
    let done: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Rules", done: done)
                .padding(.horizontal, 24).padding(.top, 20)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            ScrollView {
                RulesBody(edition: edition)
                    .padding(.horizontal, 24)
                    .padding(.top, 16).padding(.bottom, 32)
                    .frame(maxWidth: 640, alignment: .leading)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(Theme.ground.ignoresSafeArea())
    }
}

/// The title and every section. Used on the page and in the in-game sheet.
struct RulesBody: View {
    let edition: EditionInfo
    var titleSize: CGFloat = 36

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(edition.title)
                .typeface(titleSize, .semibold)
                .foregroundStyle(Theme.text)
                .padding(.bottom, 18)
            ForEach(RulesText.sections(for: edition.number), id: \.heading) { section in
                SectionLabel(section.heading)
                    .padding(.bottom, 6)
                Text(section.body)
                    .font(Typeface.font(18))
                    .lineSpacing(5)
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 20)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
