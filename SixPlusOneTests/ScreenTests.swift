import SixPlusOneEngine
import SwiftUI
import Testing
@testable import SixPlusOne

struct LayoutTests {
    private func layout(_ width: CGFloat, _ height: CGFloat, isLarge: Bool = false,
                        longSides: Bool = false, isTable: Bool = true) -> GameLayout {
        GameLayout(space: CGSize(width: width, height: height), isLarge: isLarge,
                   playersSitAtLongSides: longSides, isTable: isTable)
    }

    @Test func theBoardRunsAlongTheLongestSide() {
        #expect(layout(390, 763).isVertical)
        #expect(!layout(1180, 776, isLarge: true, longSides: true).isVertical)
    }

    @Test func playersSitAtTheSidesOnlyAtTheTableOnAnUprightScreen() {
        #expect(layout(390, 763, longSides: true).playersAtSides)
        #expect(!layout(390, 763, longSides: true, isTable: false).playersAtSides)
        #expect(!layout(1180, 776, longSides: true).playersAtSides)
        #expect(!layout(390, 763).playersAtSides)
    }

    @Test func sizesFollowTheSizeClassAndNotThePoints() {
        let phone = layout(402, 780)
        let se = layout(375, 647)
        let pad = layout(820, 1136, isLarge: true)
        let duo = layout(669, 900, isLarge: true)
        #expect(se.nameSize == phone.nameSize && se.margin == phone.margin)
        #expect(duo.nameSize == pad.nameSize && duo.margin == pad.margin)
        #expect(pad.nameSize > phone.nameSize && pad.textSize > phone.textSize)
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

struct WindowTests {
    @Test func iPhoneIsPortraitOnlyAndIPadTurnsFreely() throws {
        // The file itself: once running, the app only sees the keys for the device it is on.
        let file = Bundle.main.bundleURL.appending(path: "Info.plist")
        let info = try #require(NSDictionary(contentsOf: file) as? [String: Any])
        let phone = info["UISupportedInterfaceOrientations~iphone"] ?? info["UISupportedInterfaceOrientations"]
        #expect(phone as? [String] == ["UIInterfaceOrientationPortrait"])
        #expect((info["UISupportedInterfaceOrientations~ipad"] as? [String])?.count == 4)
    }

    /// Asks the running app, so this checks that the scene delegate is wired up.
    @Test func theSmallestWindowIsAnIPhoneSE() throws {
        #expect(SceneDelegate.minimumSize == CGSize(width: 375, height: 667))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        if let restrictions = scene.sizeRestrictions {
            #expect(restrictions.minimumSize == SceneDelegate.minimumSize)
        }
    }
}
