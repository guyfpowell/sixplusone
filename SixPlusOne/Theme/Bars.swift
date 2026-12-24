import SwiftUI
import UIKit

/// A word in a title bar, such as Done.
struct BarButton {
    let title: String
    var weight = Typeface.Weight.regular
    var underlined = false
    let action: () -> Void
}

extension View {
    /// Apple's toolbar over this screen, in the app's typeface and colours and without glass.
    func titleBar(_ title: String? = nil, color: Color = Theme.ground,
                  leading: BarButton? = nil, trailing: BarButton? = nil,
                  isShown: Bool = true) -> some View {
        NavigationStack {
            background(color.ignoresSafeArea())
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if let leading { barItem(leading, edge: .leading, placement: .topBarLeading) }
                    if let title {
                        ToolbarItem(placement: .principal) {
                            Text(title)
                                .font(Typeface.font(22, .semibold)).foregroundStyle(Theme.text)
                                .lineLimit(1).minimumScaleFactor(0.6)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                    if let trailing { barItem(trailing, edge: .trailing, placement: .topBarTrailing) }
                }
                .toolbarBackground(color, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbar(isShown ? .visible : .hidden, for: .navigationBar)
                .horizontalBar()
        }
    }

    /// Keeps the bar across the top on the iPhone Duo, where the buttons are drawn.
    @ViewBuilder private func horizontalBar() -> some View {
        if #available(iOS 27.1, *) {
            toolbarVerticalBehavior(.disabled)
        } else {
            self
        }
    }
}

/// The padding lines the word up with the page beneath it.
@ToolbarContentBuilder
private func barItem(_ button: BarButton, edge: Edge.Set, placement: ToolbarItemPlacement) -> some ToolbarContent {
    if #available(iOS 26.0, *) {
        ToolbarItem(placement: placement) { barLabel(button).fixedSize().padding(edge, 8) }.sharedBackgroundVisibility(.hidden)
    } else {
        ToolbarItem(placement: placement) { barLabel(button).fixedSize().padding(edge, 8) }
    }
}

@ViewBuilder private func barLabel(_ button: BarButton) -> some View {
    if button.underlined {
        Button(button.title, action: button.action).buttonStyle(LinkButtonStyle(size: 17))
    } else {
        Button(button.title, action: button.action)
            .buttonStyle(QuietButtonStyle(weight: button.weight,
                                          color: button.weight == .regular ? Theme.secondaryText : Theme.text,
                                          alignment: .center))
    }
}

/// Apple's segmented control in the app's typeface and colours.
enum SegmentedControl {
    static func setUp() {
        let control = UISegmentedControl.appearance()
        control.selectedSegmentTintColor = UIColor(Theme.buttonFill)
        control.backgroundColor = UIColor(Theme.lines)
        control.setTitleTextAttributes([.font: Typeface.uiFont(17), .foregroundColor: UIColor(Theme.text)], for: .normal)
        control.setTitleTextAttributes([.font: Typeface.uiFont(17), .foregroundColor: UIColor(Theme.buttonText)], for: .selected)
    }
}

extension View {
    /// The look every sheet shares.
    func sheetStyle() -> some View {
        presentationBackground(Theme.sheet)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(20)
    }

    /// A short sheet: `height` on iPhone, and as tall as its content where Apple centres it.
    /// The content scrolls if it does not fit.
    func shortSheet(height: CGFloat) -> some View {
        ViewThatFits(in: .vertical) {
            sheetColumn
            ScrollView { sheetColumn }
        }
        .presentationDetents([.height(height)])
        .fittedSheet()
        .sheetStyle()
    }

    private var sheetColumn: some View {
        VStack(alignment: .leading, spacing: 0) { self }
            .padding(.horizontal, 24).padding(.top, 28).padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func fittedSheet() -> some View {
        if #available(iOS 18.0, *) {
            presentationSizing(.form.fitted(horizontal: false, vertical: true))
        } else {
            self
        }
    }
}

extension UserInterfaceSizeClass? {
    /// The space at the left and right of a page.
    var pageMargin: CGFloat { self == .regular ? 48 : 24 }
}
