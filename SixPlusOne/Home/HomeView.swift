import SixPlusOneEngine
import SwiftData
import SwiftUI
import UIKit

extension EnvironmentValues {
    /// Set by the home screen: the game screen calls it when the iPhone Duo is closed mid-game.
    @Entry var foldGame: FoldGame?
}

/// The home screen's answer to the Duo closing mid-game. Two are equal when they are for the same game,
/// so a fresh closure on each update doesn't make every reader of the environment redraw.
struct FoldGame: Equatable {
    let game: UUID
    let run: () -> Void

    static func == (lhs: FoldGame, rhs: FoldGame) -> Bool { lhs.game == rhs.game }
}

/// A request to show something once the screen in the way has closed, because two
/// sheets or pages cannot be put up or taken down in the same breath.
struct Handoff: Equatable {
    private(set) var isAsked = false

    mutating func ask() { isAsked = true }

    /// True once, if it was asked for.
    mutating func take() -> Bool {
        defer { isAsked = false }
        return isAsked
    }
}

/// A game put by when the Duo was closed, waiting for it to open again.
struct KeepPlaying: Equatable {
    let edition: EditionInfo
    let opponents: Opponents
    let names: String
    let note: String
}

/// The shelf, the current rivalry's score and your One.
struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppModel.self) private var model
    @AppStorage(AppSettings.Key.appearance) private var appearance = Appearance.automatic

    /// Watched so that the screen follows play, purchases and changes arriving from iCloud.
    @Query private var ownership: [Ownership]
    @Query private var log: [GameLogEntry]
    @Query private var playerRows: [Player]
    @Query private var savedRows: [SavedGame]

    @State private var preGame: EditionInfo?
    @State private var freeOver: EditionInfo?
    @State private var showsPlayers = false
    @State private var showsSettings = false
    @State private var showsPurchase = false
    @State private var launch: Launch?
    @State private var pendingLaunch: Launch?
    @State private var closedNotice: EditionInfo?
    @State private var keepPlaying: KeepPlaying?
    /// The purchase page waits for the sheet or page that asked for it to finish closing.
    @State private var purchaseHandoff = Handoff()

    struct Launch: Identifiable {
        let edition: PlayableEdition
        let request: LaunchRequest

        var id: UUID { request.id }
    }

    private var library: Library { Library(context: modelContext) }

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let screen = CGSize(width: outer.size.width + insets.leading + insets.trailing,
                                height: outer.size.height + insets.top + insets.bottom)
            let isClosed = Rotation.isClosedDuo(idiom: UIDevice.current.userInterfaceIdiom, screen: screen)
            content(size: outer.size, isClosed: isClosed)
                .onChange(of: isClosed) { _, closed in
                    if !closed, keepPlaying != nil { resumeKept() }
                }
        }
        .background(Theme.ground.ignoresSafeArea())
        .background(GamePresenter(item: launch) { game in
            game.edition.makeScreen(game.request, library) { launch = nil }
                .environment(\.foldGame, FoldGame(game: game.id) { fold(game) })
                .environment(model)
                .preferredColorScheme(appearance.colorScheme)
        })
        .sheet(item: $preGame, onDismiss: {
            if let pendingLaunch { launch = pendingLaunch; self.pendingLaunch = nil }
        }) { info in
            PreGameSheet(edition: info, access: access, library: library,
                         price: model.purchases.priceText) { request in
                guard let edition = Catalogue.playable(info.number) else { return }
                pendingLaunch = Launch(edition: edition, request: request)
                preGame = nil
            }
            .presentationDetents(sheetDetents)
            .presentationBackground(Theme.sheet)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(20)
        }
        .sheet(item: $freeOver, onDismiss: openPurchaseIfAsked) { info in
            FreeGameOverSheet(edition: info, access: access, price: model.purchases.priceText,
                              keep: { confirmKeep(info) },
                              buy: { purchaseHandoff.ask(); freeOver = nil })
                .presentationDetents([.height(440)])
                .presentationBackground(Theme.sheet)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(20)
        }
        .fullScreenCover(isPresented: $showsPlayers) { PlayersPage(done: { showsPlayers = false }) }
        .fullScreenCover(isPresented: $showsSettings, onDismiss: openPurchaseIfAsked) {
            SettingsPage(done: { showsSettings = false }, buy: { purchaseHandoff.ask(); showsSettings = false })
        }
        .fullScreenCover(isPresented: $showsPurchase) {
            PurchasePage(access: access, done: { showsPurchase = false })
        }
        .task { await model.purchases.start() }
    }

    private func openPurchaseIfAsked() {
        if purchaseHandoff.take() { showsPurchase = true }
    }

    private var sheetDetents: Set<PresentationDetent> { [.fraction(0.78)] }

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

    @ViewBuilder private func content(size: CGSize, isClosed: Bool) -> some View {
        let margin: CGFloat = size.width >= 600 ? 60 : size.width <= 375 ? 28 : 34
        if isClosed, let keepPlaying {
            keepPlayingPage(keepPlaying, margin: margin)
        } else if isClosed {
            closedShelf(margin: margin)
        } else if size.width > size.height {
            landscape(size: size, margin: margin)
        } else {
            portrait(size: size, margin: margin)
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

    private func portrait(size: CGSize, margin: CGFloat) -> some View {
        let home = homeContent
        let rivalry = library.currentRivalry()
        return VStack(alignment: .leading, spacing: 0) {
            header(margin: margin)
            VStack(alignment: .leading, spacing: 0) {
                top(home, rivalry: rivalry)
                if let plate = home.plate {
                    PlateView(plate: plate, height: min(210, max(150, (size.width - margin * 2) * 0.54))) {
                        open(plate.edition)
                    }
                    .padding(.top, rivalry == nil ? 24 : 30)
                    .padding(.bottom, 26)
                }
                shelf(home, closed: false)
                    .padding(.top, home.plate == nil ? 24 : 0)
                footer(home)
                    .padding(.top, 22)
            }
            .padding(.horizontal, margin)
            .padding(.top, rivalry == nil && !home.showsTagline ? 8 : 40)
            .padding(.bottom, 16)
        }
    }

    private func landscape(size: CGSize, margin: CGFloat) -> some View {
        let home = homeContent
        let rivalry = library.currentRivalry()
        return VStack(alignment: .leading, spacing: 0) {
            header(margin: margin)
            HStack(alignment: .top, spacing: 56) {
                VStack(alignment: .leading, spacing: 0) {
                    top(home, rivalry: rivalry)
                    Spacer(minLength: 24)
                    if let plate = home.plate {
                        PlateView(plate: plate, height: 210) { open(plate.edition) }
                    }
                    footer(home).padding(.top, 22)
                }
                .frame(maxWidth: size.width * 0.4)
                shelf(home, closed: false)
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

    private func shelf(_ home: HomeContent, closed: Bool) -> some View {
        ShelfView(editions: home.spines, locked: home.locked,
                  lifted: closedNotice?.number, dimsOthers: closedNotice != nil) { info in
            open(info)
        }
        .frame(minHeight: 200)
    }

    @ViewBuilder private func footer(_ home: HomeContent) -> some View {
        if home.footnote != nil || home.offer != nil {
            // The link sits beside the note if both fit on a line, and otherwise on a line of its own.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    footnote(home)
                    Spacer(minLength: 12)
                    offerLink(home)
                }
                VStack(alignment: .leading, spacing: 0) {
                    footnote(home)
                    HStack { offerLink(home); Spacer(minLength: 0) }
                }
            }
        }
    }

    @ViewBuilder private func footnote(_ home: HomeContent) -> some View {
        if let note = home.footnote {
            Text(note).typeface(17).foregroundStyle(Theme.secondaryText)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
        }
    }

    @ViewBuilder private func offerLink(_ home: HomeContent) -> some View {
        if let offer = home.offer {
            Button(offer.title(price: model.purchases.priceText)) { showsPurchase = true }
                .buttonStyle(LinkButtonStyle(size: 17))
        }
    }

    // MARK: - The iPhone Duo, closed

    private func closedShelf(margin: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                header(margin: margin).opacity(closedNotice == nil ? 1 : 0.5)
                ShelfView(editions: EditionInfo.all(), locked: homeContent.locked,
                          lifted: closedNotice?.number, dimsOthers: closedNotice != nil) { info in
                    closedNotice = info
                }
                .padding(.horizontal, margin)
                .padding(.top, 40).padding(.bottom, 24)
            }
            if let info = closedNotice {
                Theme.dimming.ignoresSafeArea().opacity(0.55)
                    .onTapGesture { closedNotice = nil }
                    .allowsHitTesting(true)
                    .transition(.opacity)
                BottomSheetNotice(caption: info.title, title: "Open to play.",
                                  note: "Every game is played on the inside screen.")
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.easeOut(duration: 0.2), value: closedNotice)
    }

    private func keepPlayingPage(_ kept: KeepPlaying, margin: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(title: nil, done: { keepPlaying = nil })
                .padding(.top, 20)
            ZStack {
                BoardSurface(material: kept.edition.material, outline: RoundedRectangle(cornerRadius: 6))
                VStack {
                    HStack(alignment: .top) {
                        Text(kept.names.uppercased())
                            .typeface(14).tracking(2.4)
                            .foregroundStyle(kept.edition.material.labelColor.opacity(0.85))
                        Spacer()
                        Text("\(kept.edition.number)")
                            .font(Typeface.font(110, .bold))
                            .foregroundStyle(kept.edition.material.labelColor)
                            .padding(.top, -10)
                    }
                    Spacer(minLength: 0)
                    HStack {
                        Text(kept.edition.name).typeface(34, .bold)
                            .lineLimit(1).minimumScaleFactor(0.5)
                            .foregroundStyle(kept.edition.material.labelColor)
                        Spacer()
                    }
                }
                .padding(.horizontal, 22).padding(.vertical, 18)
            }
            .frame(height: 175)
            .padding(.top, 30)
            Text("Open to keep playing.")
                .typeface(34, .bold).foregroundStyle(Theme.text)
                .padding(.top, 40)
            Text(kept.note)
                .typeface(18).foregroundStyle(Theme.secondaryText)
                .padding(.top, 10)
            Spacer()
        }
        .padding(.horizontal, margin)
    }

    // MARK: - Actions

    /// A spine or a plate was tapped.
    private func open(_ info: EditionInfo) {
        if access.canPlay(info.number) {
            preGame = info
        } else {
            freeOver = info
        }
    }

    private func confirmKeep(_ info: EditionInfo) {
        library.keepAsOne(info.number)
        freeOver = nil
    }

    /// The Duo was closed during a game, which has been saved if it can be.
    private func fold(_ game: Launch) {
        launch = nil
        let number = game.edition.info.number
        guard let saved = library.savedGame(edition: number, opponents: game.request.opponents) else { return }
        let names = saved.opponents.isSolo
            ? "You v Computer"
            : "\(saved.opponents.name(.near)) v \(saved.opponents.name(.far))"
        let mover = game.edition.seatToMove(saved).map { saved.opponents.name($0) }
        let when = RelativeDate.saved(saved.savedAt, now: Date())
        let who = mover.map { $0 == "You" ? " Your move." : " \($0) to move." } ?? ""
        keepPlaying = KeepPlaying(edition: game.edition.info, opponents: saved.opponents, names: names,
                                  note: "Saved \(when).\(who)")
    }

    /// The Duo was opened again: carry straight on.
    private func resumeKept() {
        guard let kept = keepPlaying, let edition = Catalogue.playable(kept.edition.number) else { return }
        keepPlaying = nil
        guard let saved = library.savedGame(edition: kept.edition.number, opponents: kept.opponents) else { return }
        var request = LaunchRequest(opponents: saved.opponents, isTable: saved.isTable)
        request.resume = saved
        launch = Launch(edition: edition, request: request)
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

/// A short notice rising from the bottom edge.
struct BottomSheetNotice: View {
    let caption: String
    let title: String
    let note: String

    var body: some View {
        BottomSheet {
            Text(caption).typeface(16).foregroundStyle(Theme.secondaryText).padding(.top, 8)
            Text(title).typeface(36, .bold).foregroundStyle(Theme.text).padding(.top, 14)
            Text(note).typeface(18).foregroundStyle(Theme.secondaryText).padding(.top, 10).padding(.bottom, 14)
        }
    }
}
