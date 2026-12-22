import SixPlusOneEngine
import SwiftUI
import Testing
@testable import SixPlusOne

struct LayoutTests {
    @Test func theBoardRunsAlongTheLongestSide() {
        let phone = GameLayout(screen: CGSize(width: 390, height: 844), playersSitAtLongSides: false, isTable: true)
        #expect(phone.isVertical && !phone.playersAtSides)
        #expect(phone.boardSize(in: CGSize(width: 342, height: 600), ratio: 1.5) == CGSize(width: 342, height: 513))
        #expect(phone.boardSize(in: CGSize(width: 342, height: 300), ratio: 1.5) == CGSize(width: 200, height: 300))

        let wide = GameLayout(screen: CGSize(width: 1180, height: 820), playersSitAtLongSides: true, isTable: true)
        #expect(!wide.isVertical && !wide.playersAtSides)
        #expect(wide.boardSize(in: CGSize(width: 900, height: 500), ratio: 3) == CGSize(width: 900, height: 300))
        #expect(wide.boardSize(in: CGSize(width: -1, height: 500), ratio: 3) == .zero)
    }

    @Test(arguments: [(true, true), (false, false)])
    func playersSitAtTheSidesOnlyAtTheTable(isTable: Bool, atSides: Bool) {
        let layout = GameLayout(screen: CGSize(width: 390, height: 844), playersSitAtLongSides: true, isTable: isTable)
        #expect(layout.playersAtSides == atSides)
    }

    @Test func namesStepDownOnTheSmallestScreen() {
        func layout(_ width: CGFloat, _ height: CGFloat) -> GameLayout {
            GameLayout(screen: CGSize(width: width, height: height), playersSitAtLongSides: false, isTable: false)
        }
        let se = layout(375, 667)
        let phone = layout(390, 844)
        let pad = layout(820, 1180)
        #expect((se.size, phone.size, pad.size) == (.compact, .regular, .large))
        #expect(se.nameSize < phone.nameSize && phone.nameSize < pad.nameSize)
        #expect(se.textSize < phone.textSize)
        #expect(WindowSetup.minimumSize == CGSize(width: 375, height: 667))
    }

    @Test func theOpenDuoUsesPhoneSizesWithWiderMargins() {
        func layout(_ width: CGFloat, _ height: CGFloat) -> GameLayout {
            GameLayout(screen: CGSize(width: width, height: height), playersSitAtLongSides: false, isTable: true)
        }
        let inner = layout(951, 669)
        let phone = layout(390, 844)
        #expect(inner.size == .unfolded)
        #expect(layout(466, 678).size == .compact)
        #expect(inner.nameSize == phone.nameSize)
        #expect(inner.margin == 48)
    }

    @Test func panelsSitWhereTheScreensPutThem() {
        let phone = GameLayout(screen: CGSize(width: 390, height: 844), playersSitAtLongSides: false, isTable: true)
        // Screen 42, on a phone with 47 and 34 points of safe area.
        #expect(phone.edgeBaseline(.bottom, inset: 34) == 29)
        #expect(phone.edgeBaseline(.turned, inset: 47) == 7)
        #expect(phone.edgeBaseline(.top, inset: 47) == 29)
        // A deeper safe area never pushes text into it.
        #expect(phone.edgeBaseline(.turned, inset: 62) == 4)
        #expect(phone.panelHeight(.bottom, inset: 34) == 90, "\(phone.panelHeight(.bottom, inset: 34)) \(phone.size)")
    }
}

struct WordingTests {
    let eva = PlayerRef(id: UUID(), name: "Eva")
    let sam = PlayerRef(id: UUID(), name: "Sam")

    private func summary(streak: Int, winner: Seat? = .far) -> ResultSummary {
        var rivalry = Rivalry(first: eva, second: sam, firstWins: 14, secondWins: 12, draws: 3)
        rivalry.streak = Rivalry.Streak(winner: sam, count: streak)
        return ResultSummary(edition: "No.6 Draughts", end: GameEnd(winner: winner, resigned: false),
                             rivalry: rivalry, drawReason: nil)
    }

    @Test func theResultNamesTheWinnerAndTheStreak() {
        let result = summary(streak: 5)
        #expect(result.title == "Sam wins")
        #expect((result.leftName, result.leftScore, result.rightName, result.rightScore) == ("Eva", 14, "Sam", 12))
        #expect(result.line == "Sam has won five straight. Just saying.")
        #expect(summary(streak: 2).line == nil)
        #expect(summary(streak: 13).line == "Sam has won 13 straight. Just saying.")
        #expect(summary(streak: 3, winner: .near).title == "Eva wins")
    }

    @Test func soloResults() {
        let record = SoloRecord(wins: 8, losses: 4, draws: 1)
        func title(_ winner: Seat?) -> String {
            ResultSummary(edition: "", end: GameEnd(winner: winner, resigned: false), level: .medium,
                          record: record).title
        }
        #expect(title(.near) == "You win")
        #expect(title(.far) == "Computer wins")
        #expect(title(nil) == "Drawn")
    }

    @Test func sevenEditionsAndCheckersInTheUS() {
        let british = EditionInfo.all(region: .unitedKingdom)
        #expect(british.map(\.number) == Array(1...7))
        #expect(british[5].title == "No.6 Draughts")
        #expect(EditionInfo.all(region: .unitedStates)[5].name == "Checkers")
        #expect(british.map(\.material) == BoardMaterial.allCases)
    }
}

struct AssetTests {
    @Test func theFontIsBundled() {
        #expect(UIFont(name: Typeface.name, size: 16) != nil)
        #expect(Typeface.uiFont(20, .semibold).familyName.hasPrefix("Bodoni Moda"))
    }

    @Test func everyTextureIsInTheCatalog() {
        for material in BoardMaterial.allCases {
            #expect(UIImage(named: material.textureName()) != nil, "\(material)")
            #expect(UIImage(named: material.textureName(vertical: true)) != nil, "\(material)")
        }
        #expect(UIImage(named: "veneer") != nil)
    }
}

struct RotationTests {
    @Test(arguments: [
        (375.0, 667.0, false), // iPhone SE
        (440.0, 956.0, false), // the largest iPhone
        (466.0, 678.0, false), // iPhone Duo, closed
        (951.0, 669.0, true), // iPhone Duo, open
        (669.0, 951.0, true),
    ])
    func onlyTheOpenDuoTurnsAmongPhones(width: Double, height: Double, turns: Bool) {
        #expect(Rotation.isAllowed(idiom: .phone, screen: CGSize(width: width, height: height)) == turns)
    }

    @Test func iPadAlwaysTurns() {
        #expect(Rotation.isAllowed(idiom: .pad, screen: CGSize(width: 375, height: 667)))
    }

    /// Asks the running app, so this checks that the scene delegate is wired up.
    @Test func theAppAnswersForTheScreenItIsOn() throws {
        guard #available(iOS 27.0, *) else { return }
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let delegate = try #require(scene.delegate as? UIWindowSceneDelegate)
        let expected: UIInterfaceOrientationMask = Rotation.isAllowed(in: scene) ? .all : .portrait
        #expect(delegate.supportedInterfaceOrientations?(for: scene) == expected)
    }
}
