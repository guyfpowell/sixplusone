import SixPlusOneEngine
import SwiftUI

/// The screen every edition is played on. The edition supplies only its board and words.
struct GameScreen<Edition: GameEdition>: View {
    let edition: Edition
    @Bindable var session: GameSession<Edition.Rules>
    let leave: () -> Void

    @Environment(AppModel.self) private var model: AppModel?
    @Environment(\.horizontalSizeClass) private var horizontal
    @Environment(\.verticalSizeClass) private var vertical

    @State private var overlay: Overlay?
    /// Waits for the sheet to close before the next thing happens.
    @State private var next: NextStep?
    @State private var asksToResign = false
    @State private var showsPurchase = false
    @State private var isBought = false
    /// The free-game sheet is asking whether to keep the One.
    @State private var isConfirming = false
    /// Bumped when the One is kept, which the store changes without telling SwiftUI.
    @State private var ownershipChanges = 0

    var body: some View {
        ZStack {
            Theme.ground.ignoresSafeArea()
            game.accessibilityHidden(isClosed)
            if isClosed {
                OpenToKeepPlaying(edition: edition.info, names: matchNames, note: moveNote) {
                    session.save()
                    leave()
                }
            }
        }
        .background { OrientationLock(isLocked: !isClosed) }
        .sheet(item: shownOverlay, onDismiss: sheetClosed) { overlayContent($0) }
        .alert("Resign?", isPresented: whileOpen($asksToResign)) {
            Button("Cancel", role: .cancel) { asksToResign = false; session.resume() }
            Button("Resign", role: .destructive) { asksToResign = false; session.resign() }
        } message: {
            Text("\(session.opponents.name(session.resigningSeat.other)) wins this game, and it counts in your record.")
        }
        .fullScreenCover(isPresented: whileOpen($showsPurchase), onDismiss: purchaseClosed) {
            PurchasePage(access: access, done: { showsPurchase = false },
                         completed: { isBought = true; showsPurchase = false })
        }
        .onAppear { session.begin() }
        .onDisappear { session.stopThinking() }
        .task(id: session.end) {
            guard session.end != nil else { return }
            // Long enough to see how it ended.
            try? await Task.sleep(for: edition.resultDelay)
            if !Task.isCancelled { overlay = .result }
        }
    }

    private var game: some View {
        GeometryReader { proxy in
            let layout = GameLayout(space: proxy.size, isLarge: horizontal == .regular && vertical == .regular,
                                    playersSitAtLongSides: edition.playersSitAtLongSides,
                                    isTable: session.isTable)
            if layout.playersAtSides {
                HStack(spacing: 0) {
                    sidePanel(.far, layout: layout)
                    board(layout)
                    sidePanel(.near, layout: layout)
                }
                .padding(8)
            } else {
                VStack(spacing: 0) {
                    // In pass mode there is one player area, at the bottom.
                    if session.isTable || session.opponents.isSolo { stackedPanel(.far, layout: layout) }
                    board(layout).padding(.horizontal, layout.boardMargin).padding(.vertical, 12)
                    stackedPanel(isPass ? shownSeat : .near, layout: layout)
                }
                .padding(.vertical, 8)
            }
        }
    }

    /// Two people sharing the device and handing it over.
    private var isPass: Bool { !session.isTable && !session.opponents.isSolo }

    /// Who the one player area is about in pass mode: whoever's turn it is, or who won.
    private var shownSeat: Seat { session.end?.winner ?? session.seatToMove }

    // MARK: - The iPhone Duo, closed

    private var isClosed: Bool { model?.isDuoClosed ?? false }

    /// Out of the way while the iPhone Duo is closed, and back as it was when it is opened.
    private func whileOpen(_ isShown: Binding<Bool>) -> Binding<Bool> {
        Binding { isShown.wrappedValue && !isClosed } set: { if !isClosed { isShown.wrappedValue = $0 } }
    }

    private var shownOverlay: Binding<Overlay?> {
        Binding { isClosed ? nil : overlay } set: { if !isClosed { overlay = $0 } }
    }

    private var matchNames: String {
        session.opponents.isSolo
            ? "You v Computer"
            : "\(session.opponents.name(.near)) v \(session.opponents.name(.far))"
    }

    private var moveNote: String {
        guard session.end == nil else { return "" }
        let mover = session.opponents.name(session.seatToMove)
        return mover == "You" ? "Your move." : "\(mover) to move."
    }

    // MARK: - Board

    private func board(_ layout: GameLayout) -> some View {
        edition.board(BoardContext(
            state: session.state,
            lastMove: session.lastMove,
            isInteractive: session.isInteractive,
            isVertical: layout.isVertical,
            isTable: session.isTable,
            blackSeat: session.blackSeat,
            initial: initials(),
            play: session.play))
    }

    private func initials() -> (Side) -> String {
        let black = session.opponents.name(session.seat(of: .black))
        let white = session.opponents.name(session.seat(of: .white))
        let marks = Initials.marks(black, white)
        return { $0 == .black ? marks.black : marks.white }
    }

    // MARK: - Players

    private func panel(_ seat: Seat, layout: GameLayout) -> PlayerPanel {
        let solo = session.opponents.isSolo
        let computer = solo && seat == .far
        let side = session.side(of: seat)
        let playing = session.end == nil

        var status = edition.status(for: side, in: session.state,
                                    opponent: session.opponents.name(seat.other))
        var detail = edition.detail(for: side, in: session.state)
        if computer, case .solo(let level) = session.opponents {
            // Once it has won, say so.
            status = session.isThinking ? "Thinking" : playing ? nil : status
            detail = [level.title, detail].compactMap { $0 }.joined(separator: " · ")
        }
        // What the last move did is told to whoever made it. In pass mode they have handed over.
        if isPass && playing { status = status ?? "Your move." }

        // Player 1's end always, or whoever is holding the device in pass mode.
        let hasControls = seat == .near || isPass
        let canUndo = [Seat.near, .far].contains(where: session.canUndo)

        // A move in words, such as taking the first stone, is the person's own to make.
        var offer: PlayerPanel.Offer?
        if !computer, session.isInteractive, session.seatToMove == seat,
           let boardOffer = edition.offer(for: side, in: session.state) {
            offer = PlayerPanel.Offer(title: boardOffer.title) { session.play(boardOffer.move) }
        }

        return PlayerPanel(
            name: session.opponents.name(seat),
            detail: offer == nil ? detail : nil,
            status: status,
            mark: TurnMark.of(seat, toMove: session.seatToMove, end: session.end),
            offer: offer,
            undo: hasControls && canUndo ? { session.undo() } : nil,
            menu: hasControls && playing ? { openMenu() } : nil,
            layout: layout)
    }

    private func stackedPanel(_ seat: Seat, layout: GameLayout) -> some View {
        // The far player faces their own name in table mode; otherwise nothing is upside down.
        panel(seat, layout: layout)
            .padding(.horizontal, layout.margin)
            .rotationEffect(.degrees(seat == .far && session.isTable ? 180 : 0))
    }

    private func sidePanel(_ seat: Seat, layout: GameLayout) -> some View {
        var panel = panel(seat, layout: layout)
        panel.isInline = true
        return Turned(degrees: seat == .near ? -90 : 90) { panel }
            .frame(width: layout.sidePanelWidth)
    }

    // MARK: - Sheets

    private func openMenu() {
        session.pause()
        overlay = .menu
    }

    /// Closes the sheet, then does the next thing.
    private func close(then step: NextStep? = nil) {
        next = step
        overlay = nil
    }

    private func sheetClosed() {
        // Closing the iPhone Duo only puts the sheet out of the way.
        guard overlay == nil else { return }
        let step = next
        next = nil
        switch step {
        case .rules: overlay = .rules
        case .resign: asksToResign = true
        case .purchase: showsPurchase = true
        case .leave: leave()
        case nil: session.resume()
        }
    }

    private func purchaseClosed() {
        guard !showsPurchase else { return }
        // Bought: home. Otherwise back to the sheet it was opened from.
        if isBought { exits.bought() } else { overlay = .result }
    }

    @ViewBuilder private func overlayContent(_ shown: Overlay) -> some View {
        switch shown {
        case .menu:
            MenuSheet(
                title: "\(edition.info.title). \(session.matchTitle)",
                resume: { close() },
                rules: { close(then: .rules) },
                save: { session.save(); close(then: .leave) },
                resign: { close(then: .resign) },
                savesGame: !session.isFreeTry)
                .shortSheet(height: 316)
        case .rules:
            RulesPage(edition: edition.info, color: Theme.sheet) { close() }
                .presentationDetents([.large])
                .sheetStyle()
        case .result:
            if let result = session.result(info: edition.info,
                                           drawReason: edition.drawReason(in: session.state)) {
                Group {
                    if isFreeEnd {
                        FreeGameEndSheet(edition: edition.info, access: access,
                                         price: model?.purchases.priceText, title: result.title,
                                         keep: exits.keep, buy: { close(then: .purchase) },
                                         done: { close(then: .leave) }, confirming: $isConfirming)
                    } else {
                        ResultSheet(result: result,
                                    rematch: { close(); session.rematch() },
                                    done: { close(then: .leave) })
                    }
                }
                .shortSheet(height: 480)
                .interactiveDismissDisabled()
            }
        }
    }

    // MARK: - Free games

    private var exits: FreeGameExits {
        FreeGameExits(keepAsOne: { session.keepAsOne(); ownershipChanges += 1 },
                      leave: { if overlay == nil { leave() } else { close(then: .leave) } })
    }

    private var access: Access {
        _ = ownershipChanges
        return session.access(ownsAll: model?.purchases.ownsAll ?? false)
    }

    /// A free game has just finished: the Rematch of the usual result is not on offer.
    private var isFreeEnd: Bool {
        // Once it is kept the sheet stays as it is while it closes.
        session.isFreeTry && (next == .leave || !access.isOwned(edition.info.number))
    }
}
