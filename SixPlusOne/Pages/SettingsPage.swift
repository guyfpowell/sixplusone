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
        VStack(spacing: 0) {
            PageHeader(title: "Settings", done: done)
                .padding(.horizontal, 24).padding(.top, 20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    group("Appearance") {
                        choice("Automatic", isOn: appearance == .automatic) { appearance = .automatic }
                        choice("Light", isOn: appearance == .light) { appearance = .light }
                        choice("Dark", isOn: appearance == .dark) { appearance = .dark }
                    }
                    group("First move") {
                        choice("Take turns", isOn: firstMove == .takeTurns) { firstMove = .takeTurns }
                        choice("Random", isOn: firstMove == .random) { firstMove = .random }
                    }
                    group("Sound") {
                        Toggle("Sounds", isOn: $sounds).toggleStyle(LacquerToggleStyle()).rowStyle()
                        Toggle("Haptics", isOn: $haptics).toggleStyle(LacquerToggleStyle()).rowStyle()
                    }
                    group("iCloud") {
                        Toggle("Sync with iCloud", isOn: $sync).toggleStyle(LacquerToggleStyle()).rowStyle()
                        if syncFailed {
                            Text("Couldn’t change this just now. It’s been put back.")
                                .typeface(15).foregroundStyle(Theme.alert).padding(.top, 8)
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
                                .rowStyle()
                            }
                            .buttonStyle(.plain)
                        }
                        Button {
                            Task { await model.purchases.restore() }
                        } label: {
                            Text("Restore Purchases").frame(maxWidth: .infinity, alignment: .leading).rowStyle()
                        }
                        .buttonStyle(.plain)
                        if let message = model.purchases.message {
                            Text(message).typeface(15).foregroundStyle(Theme.secondaryText).padding(.top, 8)
                        }
                    }
                    if model.purchases.ownsAll {
                        Text("Six Plus One \(Self.version)")
                            .typeface(15).foregroundStyle(Theme.secondaryText)
                            .frame(maxWidth: .infinity).padding(.top, 36)
                    }
                }
                .padding(.horizontal, 24).padding(.bottom, 32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Theme.ground.ignoresSafeArea())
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

    private func group(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel(title).padding(.top, 34).padding(.bottom, 10)
            Hairline()
            content()
        }
    }

    private func choice(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                if isOn { Image(systemName: "checkmark").font(.system(size: 17, weight: .semibold)) }
            }
            .rowStyle()
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private extension View {
    /// One row: 22 point text, 56 high, a hairline beneath.
    func rowStyle() -> some View {
        font(Typeface.font(22))
            .foregroundStyle(Theme.text)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { Hairline() }
    }
}
