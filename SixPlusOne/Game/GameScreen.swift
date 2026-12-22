import SwiftUI

/// The screen every edition is played on. The edition supplies only its board and words.
struct GameScreen<Edition: GameEdition>: View {
    let edition: Edition
    @Bindable var session: GameSession<Edition.Rules>
    let leave: () -> Void

    @State private var overlay: Overlay?

    var body: some View {
        GeometryReader { outer in
            // The whole window, so that safe areas do not change the choice of layout.
            let insets = outer.safeAreaInsets
            let screen = CGSize(width: outer.size.width + insets.leading + insets.trailing,
                                height: outer.size.height + insets.top + insets.bottom)
            let layout = GameLayout(screen: screen,
                                    playersSitAtLongSides: edition.playersSitAtLongSides,
                                    isTable: session.isTable)
            ZStack {
                Theme.ground.ignoresSafeArea()
                if layout.playersAtSides {
                    HStack(spacing: 0) {
                        sidePanel(.far, layout: layout)
                        board(layout)
                        sidePanel(.near, layout: layout)
                    }
                    .padding(.horizontal, 8)
                } else {
                    VStack(spacing: 0) {
                        stackedPanel(.far, layout: layout, inset: insets.top)
                        board(layout)
                        stackedPanel(.near, layout: layout, inset: insets.bottom)
                    }
                }
                overlayView(layout, insets: insets)
            }
        }
        .animation(.easeOut(duration: 0.2), value: overlay)
        .onAppear { session.begin() }
        .onDisappear { session.stopThinking() }
        .task(id: session.end) {
            guard session.end != nil else { return }
            // Long enough to see how it ended.
            try? await Task.sleep(for: .seconds(1.2))
            if !Task.isCancelled { overlay = .result }
        }
    }

    // MARK: - Board

    private func board(_ layout: GameLayout) -> some View {
        GeometryReader { proxy in
            let space = CGSize(width: proxy.size.width - (layout.playersAtSides ? 16 : layout.boardMargin * 2),
                               height: proxy.size.height - 24)
            let size = layout.boardSize(in: space, ratio: edition.boardRatio)
            edition.board(BoardContext(
                state: session.state,
                lastMove: session.lastMove,
                isInteractive: session.isInteractive,
                isVertical: layout.isVertical,
                blackSeat: session.blackSeat,
                play: session.play))
                .frame(width: size.width, height: size.height)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }

    // MARK: - Players

    private func panel(_ seat: Seat, layout: GameLayout) -> PlayerPanel {
        let solo = session.opponents.isSolo
        let computer = solo && seat == .far
        let side = session.side(of: seat)

        var status = edition.status(for: side, in: session.state)
        var detail = edition.detail(for: side, in: session.state)
        if computer, case .solo(let level) = session.opponents {
            status = session.isThinking ? "Thinking" : nil
            detail = level.title
        } else if solo && session.isThinking {
            status = "Waiting"
        }

        let isDimmed: Bool
        if computer {
            isDimmed = true
        } else if let end = session.end {
            isDimmed = end.winner != nil && end.winner != seat
        } else {
            isDimmed = !solo && session.seatToMove != seat
        }

        // In table mode each control sits with its player; otherwise both are at the bottom.
        let playing = session.end == nil
        let undoSeat: Seat? = [Seat.near, .far].first(where: session.canUndo)
        let showsUndo = session.isTable ? undoSeat == seat : seat == .near && undoSeat != nil
        let showsMenu = playing && (session.isTable ? session.seatToMove == seat : seat == .near)

        return PlayerPanel(
            name: session.opponents.name(seat),
            detail: detail,
            status: status,
            isDimmed: isDimmed,
            undo: showsUndo ? { session.undo() } : nil,
            menu: showsMenu ? { open(.menu) } : nil,
            layout: layout)
    }

    private func stackedPanel(_ seat: Seat, layout: GameLayout, inset: CGFloat) -> some View {
        var panel = panel(seat, layout: layout)
        // The far player faces their own name in table mode; in pass mode nothing is upside down.
        let turned = seat == .far && session.isTable
        panel.place = seat == .near ? .bottom : turned ? .turned : .top
        panel.edgeInset = inset
        return panel
            .padding(.horizontal, layout.margin)
            .rotationEffect(.degrees(turned ? 180 : 0))
    }

    private func sidePanel(_ seat: Seat, layout: GameLayout) -> some View {
        var panel = panel(seat, layout: layout)
        panel.isInline = true
        return Turned(degrees: angle(facing: seat, layout: layout)) { panel }
            .frame(width: layout.sidePanelWidth)
    }

    private func angle(facing seat: Seat, layout: GameLayout) -> Double {
        if layout.playersAtSides { return seat == .near ? -90 : 90 }
        return seat == .far && session.isTable ? 180 : 0
    }

    // MARK: - Overlays

    private func open(_ next: Overlay) {
        session.pause()
        overlay = next
    }

    private func close() {
        overlay = nil
        session.resume()
    }

    @ViewBuilder private func overlayView(_ layout: GameLayout, insets: EdgeInsets) -> some View {
        if let overlay {
            Theme.dimming.ignoresSafeArea()
                .onTapGesture { if overlay != .result { close() } }
            // The result is too tall to turn sideways, so it is always upright.
            let degrees = overlay == .result ? 0 : angle(facing: session.resigningSeat, layout: layout)
            Turned(degrees: degrees) { overlayContent(overlay) }
                .environment(\.sheetEdgeInset, degrees == 0 ? insets.bottom : degrees == 180 ? insets.top : 0)
                .ignoresSafeArea()
                .transition(.opacity)
        }
    }

    @ViewBuilder private func overlayContent(_ shown: Overlay) -> some View {
        switch shown {
        case .menu:
            MenuSheet(
                title: "\(edition.info.title). \(session.matchTitle)",
                resume: close,
                rules: { overlay = .rules },
                save: { session.save(); leave() },
                resign: { overlay = .resign })
        case .rules:
            RulesPlaceholder(title: edition.info.name, done: close)
        case .resign:
            ResignDialog(
                winner: session.opponents.name(session.resigningSeat.other),
                cancel: close,
                resign: { overlay = nil; session.resign() })
        case .result:
            if let result = session.result(info: edition.info,
                                           drawReason: edition.drawReason(in: session.state)) {
                ResultSheet(
                    result: result,
                    rematch: { overlay = nil; session.rematch() },
                    done: leave)
            }
        }
    }
}
