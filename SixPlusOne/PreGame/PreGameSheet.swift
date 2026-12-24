import SixPlusOneEngine
import SwiftData
import SwiftUI

/// Who's playing, Table or Pass, and Play: screens 10, 11, 14, 15 and 59.
struct PreGameSheet: View {
    let model: PreGameModel
    let library: Library
    /// The centred panel on iPad and the open iPhone Duo, which has Cancel and Rules in a bar.
    let isPanel: Bool
    let start: (LaunchRequest) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var error: String?
    @State private var offer: Offer?
    @State private var showsRules = false
    @State private var choosing = false

    private struct Offer {
        let saved: SavedSnapshot
        let request: LaunchRequest
        let seatToMove: Seat?
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.edition.title)
                    .typeface(34, .semibold).foregroundStyle(Theme.text)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if !isPanel { rulesLink }
            }
            .padding(.top, isPanel ? 14 : 24)
            if let offer {
                resume(offer, model: model)
            } else {
                setup(model)
            }
        }
        .padding(.horizontal, 24).padding(.bottom, 16)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Inside the title bar's stack: outside it, iOS 17 lays this sheet out for ever.
        .fullScreenCover(isPresented: $showsRules) { RulesPage(edition: model.edition) { showsRules = false } }
        .sheet(isPresented: $choosing) {
            ChoosePlayersSheet(library: library, current: model.seats) { first, second in
                model.choose(first: first, second: second)
            }
            .presentationDetents([.large])
            .sheetStyle()
        }
        .titleBar(color: Theme.sheet,
                  leading: BarButton(title: "Cancel") { dismiss() },
                  trailing: BarButton(title: "Rules", underlined: true) { showsRules = true },
                  isShown: isPanel)
    }

    private var rulesLink: some View {
        Button("Rules") { showsRules = true }
            .buttonStyle(LinkButtonStyle(size: 17))
    }

    // MARK: - Setup

    @ViewBuilder private func setup(_ model: PreGameModel) -> some View {
        let bound = Bindable(model)
        if model.isFirstTime && !model.isSolo {
            ScrollView {
                firstTime(bound, model)
                tableOrPass(bound).padding(.top, 22)
            }
            .scrollBounceBehavior(.basedOnSize)
        } else {
            returning(bound, model)
        }
        if let error {
            Text(error).typeface(16).foregroundStyle(Theme.alert).padding(.top, 12)
        }
        Button("Play") { play(model) }
            .buttonStyle(MainButtonStyle())
            .padding(.top, 16)
    }

    private func tableOrPass(_ bound: Bindable<PreGameModel>) -> some View {
        Picker("Table or Pass", selection: bound.isTable) {
            Text("Table").tag(true)
            Text("Pass").tag(false)
        }
        .pickerStyle(.segmented)
        .controlSize(.large)
    }

    private func levels(_ bound: Bindable<PreGameModel>) -> some View {
        Picker("Level", selection: bound.level) {
            ForEach(Level.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .controlSize(.large)
    }

    private func firstTime(_ bound: Bindable<PreGameModel>, _ model: PreGameModel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel("Who’s playing?").padding(.top, 28)
            seatField("Player 1", player: model.seatOne, text: bound.firstName).padding(.top, 20)
            seatField("Player 2", player: model.seatTwo, text: bound.secondName).padding(.top, 22)
            UnderlinedButton(title: "Or play the computer") {
                model.selection = .solo
                error = nil
            }
            .padding(.top, 14)
        }
    }

    /// A player already in the seat, which opens Choose players, or a box to type a name in.
    @ViewBuilder private func seatField(_ label: String, player: PlayerRef?, text: Binding<String>) -> some View {
        if let player {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).typeface(15).foregroundStyle(Theme.secondaryText)
                Button { choosing = true } label: {
                    HStack {
                        Text(player.name).typeface(26).foregroundStyle(Theme.text)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Spacer()
                    }
                    .padding(.bottom, 6)
                    .overlay(alignment: .bottom) { Theme.text.opacity(0.85).frame(height: 1) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(label), \(player.name)")
                .accessibilityHint("Choose players")
            }
        } else {
            nameField(label, "Name", text: text)
        }
    }

    private func nameField(_ label: String, _ prompt: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).typeface(15).foregroundStyle(Theme.secondaryText)
            TextField(prompt, text: text, prompt: Text(prompt).foregroundStyle(Theme.secondaryText.opacity(0.7)))
                .font(Typeface.font(26))
                .foregroundStyle(Theme.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .onChange(of: text.wrappedValue) { _, new in
                    if new.count > Library.nameLimit { text.wrappedValue = String(new.prefix(Library.nameLimit)) }
                    error = nil
                }
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    (text.wrappedValue.isEmpty ? Theme.lines : Theme.text.opacity(0.85)).frame(height: 1)
                }
        }
    }

    private func returning(_ bound: Bindable<PreGameModel>, _ model: PreGameModel) -> some View {
        List(selection: chosen(model)) {
            ForEach(model.pairs) { pair in
                row(pair.title, trailing: pair.record, isOn: model.selection == .pair(pair.id))
                    .tag(PreGameModel.Selection.pair(pair.id))
            }
            if !model.isFirstTime {
                HStack {
                    UnderlinedButton(title: "Choose players") { choosing = true }
                    Spacer()
                }
                .frame(minHeight: 56)
                .choiceRow()
                .selectionDisabled()
            }
            row("You v Computer", trailing: model.isSolo ? model.soloSummary(model.level) : nil,
                isOn: model.isSolo, line: false)
                .tag(PreGameModel.Selection.solo)
            Group {
                if model.isSolo {
                    levels(bound).padding(.top, 4)
                    if model.isFirstTime {
                        HStack {
                            UnderlinedButton(title: "Or play two players") { model.selection = .typed }
                            Spacer()
                        }
                        .padding(.top, 10)
                    }
                } else {
                    tableOrPass(bound).padding(.top, 16)
                }
            }
            .choiceRow(line: false)
            .selectionDisabled()
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .overlay(alignment: .top) { Hairline() }
        .padding(.top, 18)
    }

    /// The row chosen. A list can be left with nothing chosen; who is playing can't.
    private func chosen(_ model: PreGameModel) -> Binding<PreGameModel.Selection?> {
        Binding { model.selection } set: {
            if let choice = $0 { model.selection = choice; error = nil }
        }
    }

    private func row(_ title: String, trailing: String?, isOn: Bool, line: Bool = true) -> some View {
        HStack {
            Text(title).typeface(21, isOn ? .bold : .regular).foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.6)
            Spacer()
            if let trailing {
                Text(trailing).typeface(16).foregroundStyle(Theme.secondaryText)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            Circle()
                .strokeBorder(Theme.text, lineWidth: 1.2)
                .background(Circle().fill(isOn ? Theme.text : .clear))
                .frame(width: 22, height: 22)
                .padding(.leading, 10)
        }
        .frame(minHeight: 56)
        .choiceRow(line: line)
        .choice(isOn: isOn)
    }

    // MARK: - Resume

    private func resume(_ offer: Offer, model: PreGameModel) -> some View {
        let opponents = offer.saved.opponents
        let names = opponents.isSolo ? "You v Computer" : "\(opponents.name(.near)) v \(opponents.name(.far))"
        let mover = offer.seatToMove.map { seat -> String in
            opponents.isSolo ? (seat == .near ? "Your move." : "Computer to move.") : "\(opponents.name(seat)) to move."
        }
        let when = RelativeDate.saved(offer.saved.savedAt, now: Date())
        return VStack(alignment: .leading, spacing: 0) {
            Text(names).typeface(28).foregroundStyle(Theme.text).padding(.top, 26)
            Text(["Saved \(when).", mover].compactMap { $0 }.joined(separator: " "))
                .typeface(17).foregroundStyle(Theme.secondaryText).padding(.top, 8)
            Spacer(minLength: 24)
            Button("Resume") {
                var request = offer.request
                request.resume = offer.saved
                start(request)
            }
            .buttonStyle(MainButtonStyle())
            Button("New game") { start(offer.request) }
                .buttonStyle(LinkButtonStyle(size: 18))
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
        }
    }

    // MARK: - Play

    private func play(_ model: PreGameModel) {
        do {
            let opponents = try model.opponents()
            let request = model.request(opponents)
            if let saved = model.savedGame(for: opponents) {
                let mover = Catalogue.playable(model.edition.number)?.seatToMove(saved)
                offer = Offer(saved: saved, request: request, seatToMove: mover)
            } else {
                start(request)
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
