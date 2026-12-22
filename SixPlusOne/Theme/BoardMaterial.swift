import SwiftUI

/// The material each edition is made in. Textures are tiled from the asset catalog.
enum BoardMaterial: String, CaseIterable {
    case enamel, paper, brass, baize, slate, walnut, basalt

    /// The texture running across, or down for the materials that have a grain.
    func textureName(vertical: Bool = false) -> String {
        vertical && (self == .brass || self == .walnut) ? "\(rawValue)_v" : rawValue
    }

    var hasBrassEdgeInDark: Bool { self == .slate || self == .basalt }
}

struct Texture: View {
    let name: String

    var body: some View {
        Image(name).resizable(resizingMode: .tile)
    }
}

/// A board cut from a material, in any outline.
struct BoardSurface<Outline: InsettableShape>: View {
    @Environment(\.colorScheme) private var scheme

    let material: BoardMaterial
    let outline: Outline
    var verticalGrain = false

    var body: some View {
        Texture(name: material.textureName(vertical: verticalGrain))
            .clipShape(outline)
            .overlay {
                if scheme == .dark && material.hasBrassEdgeInDark {
                    outline.strokeBorder(ImagePaint(image: Image("brass")), lineWidth: 4)
                } else if scheme == .light && material == .paper {
                    outline.strokeBorder(Theme.lines, lineWidth: 1)
                }
            }
            .shadow(color: .black.opacity(scheme == .dark ? 0.55 : 0.25), radius: 18, y: 12)
    }
}

extension BoardSurface where Outline == RoundedRectangle {
    init(material: BoardMaterial, verticalGrain: Bool = false) {
        self.init(material: material, outline: RoundedRectangle(cornerRadius: 6), verticalGrain: verticalGrain)
    }
}
