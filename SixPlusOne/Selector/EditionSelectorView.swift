import SixPlusOneEngine
import SwiftData
import SwiftUI

/// A stand-in for the home screen, which replaces it in Step 8.
struct EditionSelectorView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppSettings.Key.appearance) private var appearance = Appearance.automatic
    /// Watched so that the list follows changes, including ones arriving from iCloud.
    @Query private var playerRows: [Player]

    @State private var newName = ""
    @State private var nameError: String?
    @State private var isSolo = false
    @State private var isTable = true
    @State private var level = Level.easy
    @State private var nearID: UUID?
    @State private var farID: UUID?
    @State private var launch: Launch?
    @State private var offered: Offer?

    private struct Launch: Identifiable {
        let edition: PlayableEdition
        let request: LaunchRequest

        var id: UUID { request.id }
    }

    private struct Offer {
        let edition: PlayableEdition
        let request: LaunchRequest
        let saved: SavedSnapshot
    }

    private var library: Library { Library(context: modelContext) }

    var body: some View {
        let players = playerRows.isEmpty ? [] : library.players()
        NavigationStack {
            Form {
                Section("Players") {
                    ForEach(players) { Text($0.name) }
                    HStack {
                        TextField("Name", text: $newName)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.words)
                            .onSubmit(addPlayer)
                        Button("Add", action: addPlayer)
                    }
                    if let nameError {
                        Text(nameError).foregroundStyle(Theme.alert)
                    }
                }
                Section("Game") {
                    Picker("Against", selection: $isSolo) {
                        Text("Two players").tag(false)
                        Text("You v Computer").tag(true)
                    }
                    .pickerStyle(.segmented)
                    if isSolo {
                        Picker("Level", selection: $level) {
                            ForEach(Level.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                    } else {
                        playerPicker("Bottom", selection: $nearID, players: players)
                        playerPicker("Top", selection: $farID, players: players)
                        Picker("Mode", selection: $isTable) {
                            Text("Table").tag(true)
                            Text("Pass").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }
                }
                Section("Editions") {
                    ForEach(EditionInfo.all()) { info in
                        let playable = Catalogue.playable(info.number)
                        Button(info.title) {
                            if let playable { start(playable, players: players) }
                        }
                        .disabled(playable == nil || opponents(players) == nil)
                    }
                }
            }
            .navigationTitle("Six Plus One")
        }
        .background(GamePresenter(item: $launch) { game in
            game.edition.makeScreen(game.request, library) { launch = nil }
                .preferredColorScheme(appearance.colorScheme)
        })
        .confirmationDialog("Resume the saved game?", isPresented: Binding(
            get: { offered != nil }, set: { if !$0 { offered = nil } }), presenting: offered
        ) { offer in
            Button("Resume") {
                var request = offer.request
                request.resume = offer.saved
                open(offer.edition, request)
            }
            Button("New game") { open(offer.edition, offer.request) }
        }
    }

    private func playerPicker(_ title: String, selection: Binding<UUID?>, players: [PlayerRef]) -> some View {
        Picker(title, selection: selection) {
            Text("Choose").tag(UUID?.none)
            ForEach(players) { Text($0.name).tag(UUID?.some($0.id)) }
        }
    }

    private func opponents(_ players: [PlayerRef]) -> Opponents? {
        if isSolo { return .solo(level) }
        guard let near = players.first(where: { $0.id == nearID }),
              let far = players.first(where: { $0.id == farID }),
              near != far else { return nil }
        return .pair(near: near, far: far)
    }

    private func addPlayer() {
        do {
            try library.addPlayer(newName)
            newName = ""
            nameError = nil
        } catch {
            nameError = error.localizedDescription
        }
    }

    private func start(_ edition: PlayableEdition, players: [PlayerRef]) {
        guard let opponents = opponents(players) else { return }
        let request = LaunchRequest(opponents: opponents, isTable: isTable && !isSolo)
        if let saved = library.savedGame(edition: edition.info.number, opponents: opponents) {
            offered = Offer(edition: edition, request: request, saved: saved)
        } else {
            open(edition, request)
        }
    }

    private func open(_ edition: PlayableEdition, _ request: LaunchRequest) {
        launch = Launch(edition: edition, request: request)
    }
}
