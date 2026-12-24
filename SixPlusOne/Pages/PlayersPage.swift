import SwiftData
import SwiftUI

/// Words for the delete question, in one place so that they can be tested.
enum PlayerWords {
    static func games(_ count: Int) -> String {
        count == 1 ? "1 game" : "\(count) games"
    }

    static func deleteMessage(name: String, games: Int) -> String {
        games == 0
            ? "\(name) will be deleted. This can’t be undone."
            : "\(name)’s \(games == 1 ? "game" : "\(games) games") and every rivalry with \(name) will be deleted. This can’t be undone."
    }
}

/// Rivalries and players, screens 06 and 09.
struct PlayersPage: View {
    let done: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var playerRows: [Player]
    @Query private var log: [GameLogEntry]

    @State private var adding = false
    @State private var deleting: PlayerRef?
    @State private var asksDelete = false

    private var library: Library { Library(context: modelContext) }

    var body: some View {
        let _ = (playerRows.count, log.count)
        let rivalries = library.rivalries()
        let players = library.players().sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        // Every line in the list is a row
        // with the same 24 point edges, so nothing starts or ends further in than the rest.
        List {
            if !rivalries.isEmpty {
                heading { SectionLabel("Rivalries") }
                ForEach(Array(rivalries.enumerated()), id: \.offset) { index, rivalry in
                    rivalryRow(rivalry, isFirst: index == 0)
                }
            }
            heading {
                HStack {
                    SectionLabel("Players")
                    Spacer()
                    Button("Add a player") { adding = true }
                        .buttonStyle(LinkButtonStyle(size: 17))
                }
            }
            ForEach(players) { player in playerRow(player) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .titleBar("Players", leading: BarButton(title: "Done", action: done))
        .alert("Delete \(deleting?.name ?? "")?", isPresented: $asksDelete, presenting: deleting) { player in
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { library.deletePlayer(player) }
        } message: { player in
            Text(PlayerWords.deleteMessage(name: player.name, games: library.gameCount(of: player)))
        }
        .sheet(isPresented: $adding) {
            AddPlayerSheet(library: library) { _ in }
                .presentationDetents([.height(360)])
                .sheetStyle()
        }
    }

    private func askToDelete(_ player: PlayerRef) {
        deleting = player
        asksDelete = true
    }

    /// A section heading as a row, so that it has the same edges as the rows beneath it.
    private func heading(@ViewBuilder _ content: () -> some View) -> some View {
        content()
            .padding(.top, 20).padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { Hairline() }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24))
    }

    private func rivalryRow(_ rivalry: Rivalry, isFirst: Bool) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(rivalry.first.name) v \(rivalry.second.name)")
                    .typeface(24, isFirst ? .bold : .regular)
                    .foregroundStyle(Theme.text)
                if let date = rivalry.lastPlayed {
                    Text(RelativeDate.lastPlayed(date, now: Date()))
                        .typeface(16).foregroundStyle(Theme.secondaryText)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(rivalry.firstWins)–\(rivalry.secondWins)").typeface(32).foregroundStyle(Theme.text)
                if rivalry.draws > 0 {
                    Text("\(rivalry.draws) drawn").typeface(16).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Hairline() }
        .accessibilityElement(children: .combine)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24))
    }

    private func playerRow(_ player: PlayerRef) -> some View {
        HStack {
            Text(player.name).typeface(24).foregroundStyle(Theme.text)
            Spacer()
            Text(PlayerWords.games(library.gameCount(of: player)))
                .typeface(16).foregroundStyle(Theme.secondaryText)
        }
        .frame(minHeight: 56)
        .overlay(alignment: .bottom) { Hairline() }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24))
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete") { askToDelete(player) }.tint(Theme.alert)
        }
        .accessibilityAction(named: "Delete") { askToDelete(player) }
    }
}
