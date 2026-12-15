import SwiftUI
import XCTest
@testable import Earmark

/// The cover grids run under the iPhone Duo's vertical bar. What counts as the bar, and how far
/// a cover's caption reaches under it, decide whether a title is readable or sits behind the
/// bar's buttons.
final class VerticalBarTests: XCTestCase {
    private func insets(leading: CGFloat = 0, trailing: CGFloat = 0) -> EdgeInsets {
        EdgeInsets(top: 0, leading: leading, bottom: 0, trailing: trailing)
    }

    func testOneSidedInsetOnAPhoneIsTheBar() {
        let bar = VerticalBar(safeArea: insets(trailing: 84), onPhone: true)
        XCTAssertEqual(bar.trailing, 84, "a closed Duo insets its trailing side by the bar")
        XCTAssertEqual(bar.leading, 0)
        XCTAssertEqual(bar.edges, .trailing)

        let mirrored = VerticalBar(safeArea: insets(leading: 84), onPhone: true)
        XCTAssertEqual(mirrored.edges, .leading, "the bar can sit on the leading side")
    }

    func testLandscapePhoneInsetsBothSidesSoNothingRunsUnderTheIsland() {
        let bar = VerticalBar(safeArea: insets(leading: 62, trailing: 62), onPhone: true)
        XCTAssertEqual(bar, VerticalBar(), "both sides inset is an ordinary iPhone in landscape")
        XCTAssertTrue(bar.edges.isEmpty)
    }

    func testPadSidebarIsNotTheBar() {
        let bar = VerticalBar(safeArea: insets(leading: 320), onPhone: false)
        XCTAssertEqual(bar, VerticalBar(), "covers must not run under an iPad's tab sidebar")
    }

    func testNoInsetIsNoBar() {
        XCTAssertTrue(VerticalBar(safeArea: insets(), onPhone: true).edges.isEmpty)
    }

    func testAccessibilityTextKeepsCoversBesideTheBar() {
        let bar = VerticalBar(safeArea: insets(trailing: 84), onPhone: true)
        XCTAssertEqual(bar.unlessText(isAccessibilitySize: false), bar, "ordinary text sizes run under the bar")
        XCTAssertTrue(bar.unlessText(isAccessibilitySize: true).edges.isEmpty,
                      "at accessibility sizes the third column's title is three letters wide, so the grid stays beside the bar")
    }

    func testCoverMinimumUnderTheBarFitsThreeColumnsClosedAndSixOpen() {
        let bar = VerticalBar(safeArea: insets(trailing: 84), onPhone: true)
        let minimum = bar.minimumCover(usual: 170)
        // An adaptive grid with 16 pt margins and gutters fits this many columns.
        func columns(displayWidth: CGFloat) -> Int { Int((displayWidth - 32 + 16) / (minimum + 16)) }
        XCTAssertEqual(columns(displayWidth: 466), 3, "the closed Duo gains a third column")
        XCTAssertEqual(columns(displayWidth: 951), 6, "the open Duo gets an even count, so the fold falls in a gutter")
        XCTAssertEqual(VerticalBar().minimumCover(usual: 170), 170, "away from the bar a grid keeps its own minimum")
    }

    // A closed Duo: the scroll view is 466 wide, the bar takes its last 84. Three 134-wide
    // columns with 16 of padding and 16 between them start at 16, 166 and 316.
    private let closedDuo = VerticalBar(safeArea: EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 84), onPhone: true)

    private func container(cellMinX: CGFloat, scrollWidth: CGFloat = 466) -> CGRect {
        CGRect(x: -cellMinX, y: 0, width: scrollWidth, height: 678)
    }

    func testCaptionBesideTheBarKeepsItsWidth() {
        let overlap = closedDuo.overlap(ofWidth: 134, in: container(cellMinX: 166), rightToLeft: false)
        XCTAssertEqual(overlap, VerticalBar(), "the middle column ends at 300, short of the bar at 382")
    }

    func testCaptionInTheBarColumnWrapsAtTheBar() {
        let overlap = closedDuo.overlap(ofWidth: 134, in: container(cellMinX: 316), rightToLeft: false)
        XCTAssertEqual(overlap.trailing, 68, "the third column runs 316 to 450, 68 of it past 382")
        XCTAssertEqual(overlap.leading, 0)
    }

    func testCaptionWhollyUnderTheBarIsCappedAtItsOwnWidth() {
        let overlap = closedDuo.overlap(ofWidth: 60, in: container(cellMinX: 400), rightToLeft: false)
        XCTAssertEqual(overlap.trailing, 60, "padding never exceeds the caption's width")
    }

    func testRightToLeftMirrorsTheOverlap() {
        // In a right-to-left layout, trailing is the left of the screen.
        let overlap = closedDuo.overlap(ofWidth: 134, in: container(cellMinX: 16), rightToLeft: true)
        XCTAssertEqual(overlap.trailing, 68, "the column at the left edge runs 16 to 150, 68 of it under the bar's 84")
        XCTAssertEqual(overlap.leading, 0)
    }
}
