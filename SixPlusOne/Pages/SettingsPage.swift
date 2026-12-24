import SwiftUI

/// Settings, screens 07 and 08.
struct SettingsPage: View {
    let done: () -> Void
    let buy: () -> Void

    @Environment(AppModel.self) private var model
    @AppStorage(AppSettings.Key.appearance) private var appearance = Appearance.automatic
    @AppStorage(AppSettings.Key.firstMove) private var firstMove = FirstMove.takeTurns
    @AppStorage(AppSettings.Key.sounds) private var sounds = true
    @AppStorage(AppSettings.Key.haptics) private var haptics = true
    @State private var sync = true
    @State private var syncFailed = false

    var body: some View {
        List {
            group("Appearance") {
                choices("Appearance", selection: $appearance) {
                    Text("Automatic").tag(Appearance.automatic)
                    Text("Light").tag(Appearance.light)
                    Text("Dark").tag(Appearance.dark)
                }
            }
            group("First move") {
                choices("First move", selection: $firstMove) {
                    Text("Take turns").tag(FirstMove.takeTurns)
                    Text("Random").tag(FirstMove.random)
                }
            }
            group("Sound") {
                Toggle("Sounds", isOn: $sounds).toggleStyle(LacquerToggleStyle()).rowStyle()
                Toggle("Haptics", isOn: $haptics).toggleStyle(LacquerToggleStyle()).rowStyle()
            }
            group("iCloud") {
                Toggle("Sync with iCloud", isOn: $sync).toggleStyle(LacquerToggleStyle()).rowStyle()
                if syncFailed {
                    note("Couldn’t change this just now. It’s been put back.", color: Theme.alert)
                }
            }
            group("Purchases") {
                if !model.purchases.ownsAll {
                    Button(action: buy) {
                        HStack {
                            Text("Get the other six")
                            Spacer()
                            if let price = model.purchases.priceText {
                                Text(price).foregroundStyle(Theme.secondaryText)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .rowStyle()
                }
                Button {
                    Task { await model.purchases.restore() }
                } label: {
                    Text("Restore Purchases").frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .rowStyle()
                if let message = model.purchases.message { note(message, color: Theme.secondaryText) }
            }
            if model.purchases.ownsAll {
                Text("Six Plus One \(Self.version)")
                    .typeface(15).foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity).padding(.top, 36)
                    .plainRow()
            }
        }
        .listStyle(.plain)
        .tint(Theme.text)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .titleBar("Settings", leading: BarButton(title: "Done", action: done))
        .onAppear { sync = model.settings.syncWithICloud }
        .onChange(of: sync) { _, on in
            // Takes effect straight away; if the store can't be reopened it stays as it was.
            if !model.setSync(on) {
                syncFailed = true
                sync = model.settings.syncWithICloud
            } else {
                syncFailed = false
            }
        }
        .onDisappear { model.purchases.dismissMessage() }
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    @ViewBuilder private func group(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        SectionLabel(title)
            .padding(.top, 34).padding(.bottom, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { Hairline() }
            .plainRow()
        content()
    }

    /// Apple's list picker: a row for each choice and a tick beside the one chosen.
    private func choices<Value: Hashable>(_ title: String, selection: Binding<Value>,
                                          @ViewBuilder content: () -> some View) -> some View {
        Picker(title, selection: selection) { content().foregroundStyle(Theme.text) }
            .pickerStyle(.inline)
            .labelsHidden()
            .rowStyle()
    }

    private func note(_ text: String, color: Color) -> some View {
        Text(text).font(Typeface.font(15)).foregroundStyle(color).padding(.top, 8).plainRow()
    }
}

private extension View {
    /// A row with the page's edges and none of the list's own decoration.
    func plainRow() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24))
    }

    /// One row: 22 point text, 56 high, a hairline beneath.
    func rowStyle() -> some View {
        font(Typeface.font(22))
            .foregroundStyle(Theme.text)
            .frame(minHeight: 56)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24))
            .listRowSeparatorTint(Theme.lines)
            .listRowSeparator(.hidden, edges: .top)
            .listRowSeparator(.visible, edges: .bottom)
            .alignmentGuide(.listRowSeparatorTrailing) { $0.width }
    }
}
