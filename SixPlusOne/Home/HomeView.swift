import SixPlusOneEngine
import SwiftData
import SwiftUI

/// The shelf, the current rivalry's score and your One.
struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// Watched so that the screen follows play, purchases and changes arriving from iCloud.
    @Query private var ownership: [Ownership]
    @Query private var log: [GameLogEntry]
    @Query private var playerRows: [Player]
    @Query private var savedRows: [SavedGame]

    @State private var preGame: PreGame?
    @State private var freeOver: EditionInfo?
    @State private var isConfirming = false
    @State private var showsPlayers = false
    @State private var showsSettings = false
    @State private var showsPurchase = false
    @State private var launch: Launch?
    @State private var closedNotice: EditionInfo?
    /// Waits for the first screen to close before the next one opens.
    @State private var next: Next?
    /// The free-game sheet the purchase page was opened from.
    @State private var purchaseFrom: EditionInfo?

    struct Launch: Identifiable {
        let edition: PlayableEdition
        let request: LaunchRequest

        var id: UUID { request.id }
    }

    /// The sheet before a game, with the choices made on it so far.
    private struct PreGame: Identifiable {
        let id = UUID()
        let model: PreGameModel
    }

    private enum Next {
        case game(Launch)
        case purchase(from: EditionInfo?)
    }

    private var library: Library { Library(context: modelContext) }

    var body: some View {
        GeometryReader { outer in
            if isClosed {
                closedShelf(margin: margin)
            } else {
                content(size: outer.size)
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .sheet(item: whileOpen($preGame), onDismiss: openNext) { shown in
            PreGameSheet(model: shown.model, library: library, isPanel: sizeClass == .regular) { request in
                guard let edition = Catalogue.playable(shown.model.edition.number) else { return }
                next = .game(Launch(edition: edition, request: request))
                preGame = nil
            }
            .presentationDetents([.height(610)])
            .sheetStyle()
        }
        .sheet(item: whileOpen($freeOver), onDismiss: openNext) { info in
            FreeGameOverSheet(edition: info, access: access, price: model.purchases.priceText,
                              keep: { confirmKeep(info) },
                              buy: { next = .purchase(from: info); freeOver = nil },
                              confirming: $isConfirming)
                .shortSheet(height: 440)
        }
        .sheet(item: closedSheet) { info in
            BottomSheetNotice(caption: info.title, title: "Open to play.",
                              note: "Every game is played on the inside screen.")
                .shortSheet(height: 170)
        }
        .fullScreenCover(isPresented: $showsPlayers) { PlayersPage(done: { showsPlayers = false }) }
        .fullScreenCover(isPresented: $showsSettings, onDismiss: openNext) {
            SettingsPage(done: { showsSettings = false },
                         buy: { next = .purchase(from: nil); showsSettings = false })
        }
        .fullScreenCover(isPresented: $showsPurchase, onDismiss: purchaseClosed) {
            PurchasePage(access: access, done: { showsPurchase = false })
        }
        .fullScreenCover(item: $launch) { launch in
            launch.edition.makeScreen(launch.request, library) { self.launch = nil }
        }
        .onChange(of: isClosed) { closedNotice = nil }
        .task { await model.purchases.start() }
    }

    // MARK: - From one screen to the next

    private func openNext() {
        let step = next
        next = nil
        switch step {
        case .game(let launch): self.launch = launch
        case .purchase(let from): purchaseFrom = from; showsPurchase = true
        case nil: break
        }
    }

    /// Without a purchase, back to the sheet it was opened from.
    private func purchaseClosed() {
        let from = purchaseFrom
        purchaseFrom = nil
        if let from, !access.isOwned(from.number) { freeOver = from }
    }

    // MARK: - The iPhone Duo

    private var isClosed: Bool { model.isDuoClosed }
    private var margin: CGFloat { sizeClass.pageMargin }

    /// Out of the way while the iPhone Duo is closed, and back when it is opened.
    private func whileOpen<Item>(_ item: Binding<Item?>) -> Binding<Item?> {
        Binding { isClosed ? nil : item.wrappedValue } set: { if !isClosed { item.wrappedValue = $0 } }
    }

    private var closedSheet: Binding<EditionInfo?> {
        Binding { isClosed ? closedNotice : nil } set: { closedNotice = $0 }
    }

    // MARK: - What is owned

    private var access: Access {
        _ = (ownership.count, log.count, savedRows.count)
        return library.access(ownsAll: model.purchases.ownsAll)
    }

    private var homeContent: HomeContent {
        HomeContent(access: access, hasRivalry: library.currentRivalry() != nil,
                    lastPlayed: library.lastPlayedEdition(), editions: EditionInfo.all())
    }

    // MARK: - Layout

    @ViewBuilder private func content(size: CGSize) -> some View {
        if size.width > size.height {
            landscape(margin: margin)
        } else {
            portrait(margin: margin)
        }
    }

    private func header(margin: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Six Plus One")
                .typeface(28, .semibold).foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Players") { showsPlayers = true }
            Button("Settings") { showsSettings = true }
                .padding(.leading, 16)
        }
        .buttonStyle(HeaderLinkStyle())
        .padding(.horizontal, margin)
        .padding(.top, 20)
    }

    private func portrait(margin: CGFloat) -> some View {
        let home = homeContent
        let rivalry = library.currentRivalry()
        return VStack(alignment: .leading, spacing: 0) {
            header(margin: margin)
            VStack(alignment: .leading, spacing: 0) {
                top(home, rivalry: rivalry)
                if let plate = home.plate {
                    PlateView(plate: plate) { open(plate.edition) }
                        .frame(minHeight: 100, maxHeight: 175)
                    .padding(.top, rivalry == nil ? 24 : 30)
                    .padding(.bottom, 26)
                }
                shelf(home)
                    .padding(.top, home.plate == nil ? 24 : 0)
                footer(home)
                    .padding(.top, 22)
            }
            .padding(.horizontal, margin)
            .padding(.top, rivalry == nil && !home.showsTagline ? 8 : 40)
            .padding(.bottom, 16)
        }
    }

    private func landscape(margin: CGFloat) -> some View {
        let home = homeContent
        let rivalry = library.currentRivalry()
        return VStack(alignment: .leading, spacing: 0) {
            header(margin: margin)
            HStack(alignment: .top, spacing: 56) {
                VStack(alignment: .leading, spacing: 0) {
                    top(home, rivalry: rivalry)
                    Spacer(minLength: 24)
                    if let plate = home.plate {
                        PlateView(plate: plate) { open(plate.edition) }
                            .frame(minHeight: 100, maxHeight: 210)
                    }
                    footer(home).padding(.top, 22)
                }
                shelf(home)
            }
            .padding(.horizontal, margin)
            .padding(.top, 36)
            .padding(.bottom, 20)
        }
    }

    @ViewBuilder private func top(_ home: HomeContent, rivalry: Rivalry?) -> some View {
        if let rivalry {
            ScoreBlock(rivalry: rivalry)
        } else if home.showsTagline {
            Text(HomeContent.tagline)
                .font(Typeface.font(30)).lineSpacing(8)
                .foregroundStyle(Theme.text)
                .padding(.top, 12)
        }
    }

    private func shelf(_ home: HomeContent) -> some View {
        ShelfView(editions: home.spines, locked: home.locked) { open($0) }
        .frame(minHeight: 160)
    }

    @ViewBuilder private func footer(_ home: HomeContent) -> some View {
        if home.footnote != nil || home.offer != nil {
            HStack(alignment: .firstTextBaseline) {
                footnote(home)
                Spacer(minLength: 12)
                offerLink(home)
            }
        }
    }

    @ViewBuilder private func footnote(_ home: HomeContent) -> some View {
        if let note = home.footnote {
            Text(note).typeface(17).foregroundStyle(Theme.secondaryText)
                .lineLimit(1).minimumScaleFactor(0.75)
        }
    }

    @ViewBuilder private func offerLink(_ home: HomeContent) -> some View {
        if let offer = home.offer {
            Button(offer.title(price: model.purchases.priceText)) { showsPurchase = true }
                .buttonStyle(LinkButtonStyle(size: 17, shrinks: true))
        }
    }

    // MARK: - The iPhone Duo, closed

    private func closedShelf(margin: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(margin: margin).opacity(closedNotice == nil ? 1 : 0.5)
            ShelfView(editions: EditionInfo.all(), locked: homeContent.locked,
                      lifted: closedNotice?.number, dimsOthers: closedNotice != nil) { info in
                closedNotice = info
            }
            .padding(.horizontal, margin)
            .padding(.top, 40).padding(.bottom, 24)
        }
    }

    // MARK: - Actions

    /// A spine or a plate was tapped.
    private func open(_ info: EditionInfo) {
        if access.canPlay(info.number) {
            preGame = PreGame(model: PreGameModel(edition: info, isOwned: access.isOwned(info.number),
                                                  library: library))
        } else {
            isConfirming = false
            freeOver = info
        }
    }

    private func confirmKeep(_ info: EditionInfo) {
        library.keepAsOne(info.number)
        freeOver = nil
    }
}

/// Players and Settings in the header.
struct HeaderLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.font(18))
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(Theme.secondaryText)
            .frame(minHeight: 44)
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

/// The words of a short notice.
struct BottomSheetNotice: View {
    let caption: String
    let title: String
    let note: String

    var body: some View {
        Text(caption).typeface(16).foregroundStyle(Theme.secondaryText).padding(.top, 8)
        Text(title).typeface(36, .bold).foregroundStyle(Theme.text).padding(.top, 14)
        Text(note).typeface(18).foregroundStyle(Theme.secondaryText).padding(.top, 10).padding(.bottom, 14)
    }
}
