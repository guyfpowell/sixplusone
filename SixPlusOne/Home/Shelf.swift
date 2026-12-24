import SwiftUI

/// One edition standing on the shelf: its number at the top, its name up the spine.
struct SpineView: View {
    let edition: EditionInfo
    let isLocked: Bool
    var isLifted = false
    /// The size every spine name is set at, worked out once for the shelf.
    let titleSize: CGFloat

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let ink = edition.material.labelColor
            ZStack(alignment: .top) {
                Texture(name: edition.material.textureName(vertical: true))
                    .overlay {
                        LinearGradient(colors: [.white.opacity(0.14), .clear, .black.opacity(0.18)],
                                       startPoint: .leading, endPoint: .trailing)
                    }
                VStack(spacing: 0) {
                    Text("\(edition.number)")
                        .font(Typeface.font(width * 0.62, .bold))
                        .foregroundStyle(ink)
                        .padding(.top, width * 0.16)
                    Spacer(minLength: 0)
                    spineTitle(size: titleSize, ink: ink)
                    if isLocked {
                        Image(systemName: "lock")
                            .font(.system(size: width * 0.42, weight: .regular))
                            .foregroundStyle(ink)
                            .padding(.top, 14)
                            .accessibilityHidden(true)
                    }
                    Spacer().frame(height: 16)
                }
            }
            .frame(width: width, height: proxy.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.28), radius: 3, x: 0, y: 1)
            .offset(y: isLifted ? -14 : 0)
        }
    }

    /// The name set to read upwards. Rotating alone would leave the layout the old way round.
    private func spineTitle(size: CGFloat, ink: Color) -> some View {
        let length = Self.length(of: edition.name, size: size)
        let height = size * 1.3
        return Text(edition.name)
            .font(Typeface.font(size, .semibold))
            .foregroundStyle(ink)
            .fixedSize()
            .frame(width: length, height: height)
            .rotationEffect(.degrees(-90))
            .frame(width: height, height: length)
    }

    /// The one size for every name on a shelf of spines `width` wide and at least `height` tall:
    /// the largest, up to 17, at which the longest name fits above a lock, even on a spine that has one.
    static func commonSize(width: CGFloat, height: CGFloat, names: [String]) -> CGFloat {
        let cap = min(17, max(9, width * 0.36))
        let room = height - width * 1.35 - width * 0.62 - 22
        guard let longest = names.max(by: { $0.count < $1.count }), room > 0 else { return 9 }
        let atOne = length(of: longest, size: 1) - 2
        return max(7, min(cap, (room - 2) / atOne))
    }

    static func length(of name: String, size: CGFloat) -> CGFloat {
        ceil((name as NSString).size(withAttributes: [.font: Typeface.uiFont(size, .semibold)]).width) + 2
    }
}

/// The spines side by side on a walnut shelf. Each stands a little differently, as on the screens.
struct ShelfView: View {
    let editions: [EditionInfo]
    let locked: Set<Int>
    var lifted: Int?
    var dimsOthers = false
    let select: (EditionInfo) -> Void

    static let plank: CGFloat = 14
    private static let steps: [CGFloat] = [0, 16, -6, 8, -10, 4, 12]
    private static let gap: CGFloat = 12

    var body: some View {
        GeometryReader { proxy in
            let count = CGFloat(max(editions.count, 1))
            let width = min(70, (proxy.size.width - Self.gap * (count - 1)) / count)
            let room = max(0, proxy.size.height - Self.plank - 14)
            // The shortest spine on the shelf sets the size, so no spine is set smaller than another.
            let shortest = max(60, room - 16 + (Self.steps.min() ?? 0))
            let titleSize = SpineView.commonSize(width: width, height: shortest,
                                                 names: EditionInfo.all().map(\.name))
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: Self.gap) {
                    ForEach(editions) { edition in
                        let step = Self.steps[(edition.number - 1) % Self.steps.count]
                        Button { select(edition) } label: {
                            SpineView(edition: edition, isLocked: locked.contains(edition.number),
                                      isLifted: lifted == edition.number, titleSize: titleSize)
                        }
                        .buttonStyle(.plain)
                        .frame(width: width, height: max(60, room - 16 + step))
                        .opacity(dimsOthers && lifted != edition.number ? 0.35 : 1)
                        .accessibilityLabel(edition.title + (locked.contains(edition.number) ? ", free game played" : ""))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                Plank()
                    .frame(height: Self.plank)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}

private struct Plank: View {
    var body: some View {
        Texture(name: "walnut")
            .overlay { Color.black.opacity(0.18) }
            .clipShape(RoundedRectangle(cornerRadius: 2))
            .shadow(color: .black.opacity(0.35), radius: 10, y: 8)
    }
}

/// Your One, or the edition played last, pulled from the shelf.
struct PlateView: View {
    let plate: HomeContent.Plate
    let action: () -> Void

    var body: some View {
        Button(action: action) { EditionPlate(edition: plate.edition, caption: plate.caption) }
            .buttonStyle(.plain)
            .accessibilityLabel("\(plate.caption), \(plate.edition.title)")
    }
}

/// A plate cut from an edition's material, with its number and name. It fills the height it is given.
struct EditionPlate: View {
    let edition: EditionInfo
    let caption: String

    var body: some View {
        let ink = edition.material.labelColor
        GeometryReader { proxy in
            let height = proxy.size.height
            ZStack {
                BoardSurface(material: edition.material, outline: RoundedRectangle(cornerRadius: 6))
                VStack {
                    HStack(alignment: .top) {
                        Text(caption.uppercased())
                            .typeface(14).tracking(2.4)
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .foregroundStyle(ink.opacity(0.85))
                        Spacer()
                        Text("\(edition.number)")
                            .typeface(height * 0.62, .bold)
                            .foregroundStyle(ink)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 22).padding(.vertical, 18)
                VStack {
                    Spacer(minLength: 0)
                    HStack {
                        Text(edition.name)
                            .typeface(min(34, height * 0.2), .bold)
                            .lineLimit(1).minimumScaleFactor(0.5)
                            .foregroundStyle(ink)
                        Spacer(minLength: height * 0.5)
                    }
                }
                .padding(.horizontal, 22).padding(.vertical, 18)
            }
        }
    }
}

/// "Eva 23, Christopher 19, 4 drawn" and the streak line.
struct ScoreBlock: View {
    let rivalry: Rivalry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                column(rivalry.first.name, rivalry.firstWins, alignment: .leading)
                Spacer()
                if rivalry.draws > 0 {
                    Text("\(rivalry.draws) drawn")
                        .typeface(16).foregroundStyle(Theme.secondaryText)
                    Spacer()
                }
                column(rivalry.second.name, rivalry.secondWins, alignment: .trailing)
            }
            if let line = rivalry.streakLine {
                Text(line)
                    .typeface(17).foregroundStyle(Theme.secondaryText)
                    .padding(.top, 14)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func column(_ name: String, _ score: Int, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            Text(name.uppercased())
                .typeface(14).tracking(2.4).lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(Theme.secondaryText)
            Text("\(score)")
                .typeface(68).foregroundStyle(Theme.text)
        }
    }
}
