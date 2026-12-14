import OSLog
import SwiftUI

/// The iPhone Duo's vertical bar, as a safe area reports it: a phone's inset on one side only.
///
/// Other iPhones in landscape inset both sides (the island and the corners), so "exactly one
/// side" picks out the bar. An iPad's tab sidebar is a one-sided inset too, and covers must not
/// run under that, which is why this asks for a phone first.
struct VerticalBar: Equatable {
    var leading: CGFloat = 0
    var trailing: CGFloat = 0

    init() {}

    init(safeArea: EdgeInsets, onPhone: Bool) {
        guard onPhone else { return }
        if safeArea.trailing > 0, safeArea.leading == 0 { trailing = safeArea.trailing }
        if safeArea.leading > 0, safeArea.trailing == 0 { leading = safeArea.leading }
    }

    var edges: Edge.Set {
        var edges: Edge.Set = []
        if leading > 0 { edges.insert(.leading) }
        if trailing > 0 { edges.insert(.trailing) }
        return edges
    }

    /// Empty at accessibility text sizes. The column the bar adds leaves its title three or
    /// four letters wide there, so the covers keep beside the bar.
    func unlessText(isAccessibilitySize: Bool) -> VerticalBar {
        isAccessibilitySize ? VerticalBar() : self
    }

    /// How far a box `width` wide reaches under the bar. `container` is the scroll view's
    /// bounds in the box's own coordinates.
    func overlap(ofWidth width: CGFloat, in container: CGRect, rightToLeft: Bool) -> VerticalBar {
        let left = rightToLeft ? trailing : leading
        let right = rightToLeft ? leading : trailing
        let underLeft = left > 0 ? min(max(container.minX + left, 0), width) : 0
        let underRight = right > 0 ? min(max(width - (container.maxX - right), 0), width) : 0
        var found = VerticalBar()
        found.leading = rightToLeft ? underRight : underLeft
        found.trailing = rightToLeft ? underLeft : underRight
        return found
    }
}

extension EnvironmentValues {
    /// The bar the enclosing scroll view runs under. Empty everywhere else.
    @Entry var verticalBar = VerticalBar()
}

extension View {
    /// Lets a scroll view of covers run under the bar, so a grid gains a column there. The bar's
    /// buttons float over the covers, as they float over any app's content.
    ///
    /// Inside it, a row or control keeps beside the bar with `clearOfVerticalBar()`, and the
    /// text under a cover wraps at the bar with `wrappingClearOfVerticalBar()`.
    func runsUnderVerticalBar() -> some View {
        modifier(RunsUnderVerticalBar())
    }

    /// Keeps a full-width row or control beside the bar inside a scroll view that runs under it.
    /// Does nothing anywhere else.
    func clearOfVerticalBar() -> some View {
        modifier(ClearOfVerticalBar())
    }

    /// For the text under a cover: a column that reaches under the bar would have its title cut
    /// off by the bar's buttons, so it wraps at the bar instead.
    func wrappingClearOfVerticalBar() -> some View {
        modifier(WrapClearOfVerticalBar())
    }
}

private struct RunsUnderVerticalBar: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var measured = VerticalBar()

    func body(content: Content) -> some View {
        let onPhone = UIDevice.current.userInterfaceIdiom == .phone
        let bar = measured.unlessText(isAccessibilitySize: typeSize.isAccessibilitySize)
        return content
            .environment(\.verticalBar, bar)
            .ignoresSafeArea(.container, edges: bar.edges)
            // Measured out here, where the safe area still has the bar in it. The scroll view
            // itself stops seeing the inset once it runs under it.
            .onGeometryChange(for: VerticalBar.self) { geometry in
                VerticalBar(safeArea: geometry.safeAreaInsets, onPhone: onPhone)
            } action: { found in
                measured = found
                Logger.ui.debug("[bar] scroll view measured leading \(found.leading) trailing \(found.trailing)")
            }
    }
}

private struct ClearOfVerticalBar: ViewModifier {
    @Environment(\.verticalBar) private var bar

    func body(content: Content) -> some View {
        content.padding(.leading, bar.leading).padding(.trailing, bar.trailing)
    }
}

private struct WrapClearOfVerticalBar: ViewModifier {
    @Environment(\.verticalBar) private var bar
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var overlap = VerticalBar()

    func body(content: Content) -> some View {
        let bar = bar
        let rightToLeft = layoutDirection == .rightToLeft
        return content
            .padding(.leading, overlap.leading)
            .padding(.trailing, overlap.trailing)
            // The box that is measured spans the cell, so padding the text cannot move it.
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: VerticalBar.self) { geometry in
                guard !bar.edges.isEmpty,
                      let container = geometry.bounds(of: .scrollView(axis: .vertical)) else { return VerticalBar() }
                return bar.overlap(ofWidth: geometry.size.width, in: container, rightToLeft: rightToLeft)
            } action: { overlap = $0 }
    }
}
