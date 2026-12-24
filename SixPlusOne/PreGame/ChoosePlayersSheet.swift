import SwiftUI

/// Which two players take the seats, screen 12.
struct ChoosePlayersSheet: View {
    let library: Library
    /// The players in the seats now, if any.
    let current: (first: PlayerRef?, second: PlayerRef?)
    let done: (PlayerRef?, PlayerRef?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var players: [PlayerRef] = []
    @State private var first: PlayerRef?
    @State private var second: PlayerRef?
    @State private var adding = false

    private var sorted: [PlayerRef] {
        players.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(heading).typeface(30, .semibold).foregroundStyle(Theme.text)
                Spacer()
                if first != nil && second != nil {
                    Button("Swap seats") { swap(&first, &second) }
                        .buttonStyle(LinkButtonStyle(size: 17))
                }
            }
            .padding(.top, 20).padding(.bottom, 8)
            Hairline()
            List(selection: tapped) {
                ForEach(sorted) { player in
                    let seat = seat(of: player)
                    HStack {
                        Text(player.name)
                            .typeface(22, seat == nil ? .regular : .bold)
                            .foregroundStyle(Theme.text)
                        Spacer()
                        if let seat {
                            Text("Seat \(seat)").typeface(15, .semibold)
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                    .frame(minHeight: 58)
                    .choiceRow()
                    .choice(isOn: seat != nil)
                    .tag(player)
                }
                HStack {
                    UnderlinedButton(title: "Add a player") { adding = true }
                    Spacer()
                }
                .frame(minHeight: 64)
                .choiceRow(line: false)
                .selectionDisabled()
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        // Inside the title bar's stack: outside it, iOS 17 lays this sheet out for ever.
        .sheet(isPresented: $adding) {
            AddPlayerSheet(library: library) { added in
                players = library.players()
                toggle(added)
            }
            .presentationDetents([.height(360)])
            .sheetStyle()
        }
        .titleBar("Choose players", color: Theme.sheet,
                  leading: BarButton(title: "Cancel") { dismiss() },
                  trailing: BarButton(title: "Done", weight: .semibold, action: finish))
        .task {
            players = library.players()
            first = current.first.flatMap { seat in players.first { $0.id == seat.id } }
            second = current.second.flatMap { seat in players.first { $0.id == seat.id } }
        }
    }

    /// Two seats are filled from one list, so each tap is taken as it comes and nothing stays selected.
    private var tapped: Binding<PlayerRef?> {
        Binding { nil } set: { if let player = $0 { toggle(player) } }
    }

    private var heading: String {
        if let first, let second { return "\(first.name) v \(second.name)" }
        return "Pick two players"
    }

    private func seat(of player: PlayerRef) -> Int? {
        player == first ? 1 : player == second ? 2 : nil
    }

    /// Fills seat 1 then seat 2; tapping a chosen player frees their seat. A third replaces seat 2.
    private func toggle(_ player: PlayerRef) {
        if player == first { first = nil } else if player == second { second = nil }
        else if first == nil { first = player }
        else if second == nil { second = player }
        else { second = player }
    }

    /// Done always closes the sheet. A list of rivalries changes only if both seats are filled;
    /// the sheet's owner decides that.
    private func finish() {
        done(first, second)
        dismiss()
    }
}

extension View {
    /// A row that can be chosen, spoken as one thing.
    func choice(isOn: Bool) -> some View {
        accessibilityElement(children: .combine)
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// A row of a list that is chosen from, with its edges set by the page and a hairline beneath.
    func choiceRow(line: Bool = true) -> some View {
        frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { if line { Hairline() } }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets())
    }
}

enum PlayerPick {
    /// Both seats, if both are filled.
    static func pair(_ first: PlayerRef?, _ second: PlayerRef?) -> (PlayerRef, PlayerRef)? {
        guard let first, let second else { return nil }
        return (first, second)
    }
}

/// A name for a new player, screen 13.
struct AddPlayerSheet: View {
    let library: Library
    let added: (PlayerRef) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var error: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Name").typeface(15).foregroundStyle(Theme.secondaryText).padding(.top, 12)
            TextField("Name", text: $name)
                .font(Typeface.font(28))
                .foregroundStyle(Theme.text)
                .focused($focused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .onSubmit(add)
                .onChange(of: name) { _, new in
                    if new.count > Library.nameLimit { name = String(new.prefix(Library.nameLimit)) }
                    error = nil
                }
                .padding(.top, 6).padding(.bottom, 8)
                .overlay(alignment: .bottom) { Theme.text.opacity(0.85).frame(height: 1) }
            Text(error ?? " ").typeface(18).foregroundStyle(Theme.alert).padding(.top, 14)
            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .titleBar("Add a player", color: Theme.sheet,
                  leading: BarButton(title: "Cancel") { dismiss() },
                  trailing: BarButton(title: "Add", action: add))
        .onAppear { focused = true }
    }

    private func add() {
        do {
            let player = try library.addPlayer(name)
            added(player)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
