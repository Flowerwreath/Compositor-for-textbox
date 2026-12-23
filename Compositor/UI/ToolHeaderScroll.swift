import SwiftUI

/// Where a tool bar's controls are scrolled to, and so whether some are out of sight at either end.
nonisolated struct ToolHeaderOverflow: Equatable {
    var offset: CGFloat = 0
    var contentWidth: CGFloat = 0
    var visibleWidth: CGFloat = 0

    /// Less than this out of sight is rounding, not a control.
    private static let slack: CGFloat = 2
    private var end: CGFloat { max(0, contentWidth - visibleWidth) }
    var hidesLeading: Bool { offset > Self.slack }
    var hidesTrailing: Bool { offset < end - Self.slack }

    /// Where an arrow scrolls to: most of a bar's width on, so a control cut off at the edge is seen whole, or the end.
    func target(forward: Bool) -> CGFloat {
        let step = visibleWidth * 0.75
        return min(end, max(0, offset + (forward ? step : -step)))
    }
}

/// A tool bar's controls in one row. In a window too narrow for them it scrolls, with a fade and an arrow at each end
/// that has more: without those, controls past the edge looked as if they didn't exist.
struct ToolHeaderScroll<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var overflow = ToolHeaderOverflow()
    @State private var position = ScrollPosition(edge: .leading)
    private static var fade: CGFloat { 44 }

    var body: some View {
        ScrollView(.horizontal) { content }
            .scrollIndicators(.never)
            .scrollPosition($position)
            .onScrollGeometryChange(for: ToolHeaderOverflow.self) {
                ToolHeaderOverflow(offset: $0.contentOffset.x, contentWidth: $0.contentSize.width, visibleWidth: $0.containerSize.width)
            } action: { _, new in overflow = new }
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .init(x: 0.45, y: 0.5), endPoint: .trailing)
                        .frame(width: overflow.hidesLeading ? Self.fade : 0)
                    Rectangle()
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .init(x: 0.55, y: 0.5))
                        .frame(width: overflow.hidesTrailing ? Self.fade : 0)
                }
            }
            .overlay(alignment: .leading) {
                if overflow.hidesLeading { arrow("chevron.left", "Show the previous options", forward: false) }
            }
            .overlay(alignment: .trailing) {
                if overflow.hidesTrailing { arrow("chevron.right", "Show more options", forward: true) }
            }
    }

    private func arrow(_ symbol: String, _ title: LocalizedStringKey, forward: Bool) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { position.scrollTo(x: overflow.target(forward: forward)) }
        } label: {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold))
                .frame(width: 22, height: 24)
                .background(CompositorAppearance.ink.opacity(0.12), in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(title).accessibilityLabel(title)
        .accessibilityIdentifier(forward ? "moreToolOptions" : "previousToolOptions")
    }
}
