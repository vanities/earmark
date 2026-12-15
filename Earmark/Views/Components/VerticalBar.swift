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

    /// The narrowest a cover may be in a grid: its `usual` minimum, or 126 under the bar.
    ///
    /// The Duo is 466 pt wide closed and 951 open. With 16 pt margins and gutters, 126 fits
    /// three columns closed and six open, and an even count puts the open display's fold in a
    /// gutter. A grid's own minimum is sized for the column beside the bar or for an iPad, and
    /// would spend the bar's width on wider covers instead of one more column.
    func minimumCover(usual: CGFloat) -> CGFloat {
        edges.isEmpty ? usual : 126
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
    /// buttons float over the covers, as they float over any app's content. Pass `false` where
    /// the grid would gain no column, and it lays out beside the bar as before.
    ///
    /// Inside it, a row or control keeps beside the bar with `clearOfVerticalBar()`, and what
    /// sits on or under a cover with `besideVerticalBar()`.
    func runsUnderVerticalBar(_ runs: Bool = true) -> some View {
        modifier(RunsUnderVerticalBar(runs: runs))
    }

    /// Keeps a full-width row or control beside the bar inside a scroll view that runs under it.
    /// Does nothing anywhere else.
    func clearOfVerticalBar() -> some View {
        modifier(ClearOfVerticalBar())
    }

    /// For what sits on or under a cover: its caption, a badge, a progress bar. In the column
    /// that reaches under the bar these would sit behind the bar's buttons, so they are held to
    /// the part of the cover beside the bar. A title wraps there, and a trailing badge moves in.
    ///
    /// Takes one view. A `Group` of two caption lines came back as one centered stack with its
    /// own spacing, on every device, so wrap a caption's lines in a `VStack` first.
    func besideVerticalBar(alignment: Alignment = .leading) -> some View {
        modifier(BesideVerticalBar(alignment: alignment))
    }
}

/// Hands the bar to a grid built by the page itself, whose own environment is the page's and
/// so never has the bar in it.
struct VerticalBarReader<Content: View>: View {
    @Environment(\.verticalBar) private var bar
    @ViewBuilder let content: (VerticalBar) -> Content

    var body: some View { content(bar) }
}

private struct RunsUnderVerticalBar: ViewModifier {
    let runs: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var measured = VerticalBar()

    func body(content: Content) -> some View {
        let onPhone = UIDevice.current.userInterfaceIdiom == .phone
        let bar = runs ? measured.unlessText(isAccessibilitySize: typeSize.isAccessibilitySize) : VerticalBar()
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

private struct BesideVerticalBar: ViewModifier {
    let alignment: Alignment
    @Environment(\.verticalBar) private var bar
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var overlap = VerticalBar()

    func body(content: Content) -> some View {
        let bar = bar
        let rightToLeft = layoutDirection == .rightToLeft
        return content
            .padding(.leading, overlap.leading)
            .padding(.trailing, overlap.trailing)
            // The box that is measured spans the cell, so padding what is in it cannot move it.
            // Away from the bar there is no box, and the view lays out exactly as it did.
            .frame(maxWidth: bar.edges.isEmpty ? nil : .infinity, alignment: alignment)
            .onGeometryChange(for: VerticalBar.self) { geometry in
                guard !bar.edges.isEmpty,
                      let container = geometry.bounds(of: .scrollView(axis: .vertical)) else { return VerticalBar() }
                return bar.overlap(ofWidth: geometry.size.width, in: container, rightToLeft: rightToLeft)
            } action: { overlap = $0 }
    }
}
