import Foundation
import SixPlusOneEngine

extension Level {
    var title: String { rawValue.capitalized }
}

/// The words and scores on the result sheet. The near player is on the left.
struct ResultSummary: Equatable {
    let edition: String
    let title: String
    let leftName: String
    let leftScore: Int
    let rightName: String
    let rightScore: Int
    let draws: Int
    let line: String?

    init(edition: String, end: GameEnd, rivalry: Rivalry, drawReason: String?) {
        self.edition = edition
        leftName = rivalry.first.name
        rightName = rivalry.second.name
        leftScore = rivalry.firstWins
        rightScore = rivalry.secondWins
        draws = rivalry.draws
        title = end.winner.map { "\($0 == .near ? rivalry.first.name : rivalry.second.name) wins" } ?? "Drawn"
        if end.winner == nil {
            line = drawReason
        } else if let streak = rivalry.streak, streak.count >= 3 {
            line = "\(streak.winner.name) has won \(Self.words(streak.count)) straight. Just saying."
        } else {
            line = nil
        }
    }

    init(edition: String, end: GameEnd, level: Level, record: SoloRecord) {
        self.edition = edition
        leftName = "You"
        rightName = level.title
        leftScore = record.wins
        rightScore = record.losses
        draws = record.draws
        title = end.winner.map { $0 == .near ? "You win" : "Computer wins" } ?? "Drawn"
        line = "Your record against \(level.title)."
    }

    static func words(_ count: Int) -> String {
        let small = ["zero", "one", "two", "three", "four", "five", "six",
                     "seven", "eight", "nine", "ten", "eleven", "twelve"]
        return small.indices.contains(count) ? small[count] : "\(count)"
    }
}
