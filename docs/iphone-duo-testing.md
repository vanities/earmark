# iPhone Duo simulator testing

Verified locally on 2026-10-04 with Xcode Duo 27.1 (24A94403), the iOS 27.1 simulator (24A94401), and `agent-device@0.21.20`. This is local simulator evidence; physical-device and hosted-CI pose control have not been verified.

## Toolchain and tool versions

Scope the Duo toolchain to each command. Keep the normal Xcode selection intact:

```sh
export DEVELOPER_DIR=/Applications/Xcode-Duo-beta.app/Contents/Developer
xcrun simctl list devices available
```

Select the intended simulator by its full UDID. Our review simulator is `3C2C0377-69D7-432C-A82A-0DEA70E77A5B`; another machine must use its own. Swiftchan's current dependency build additionally needs the installed 27.2 beta toolchain; pose commands use the Duo 27.1 toolchain.

The previously installed XcodeBuildMCP CLI was 2.6.2. Upstream 2.7.0 adds Xcode 27 Device Hub support; 2.7.1 renames the package to **MobileBuildMCP**. Pinned `npx --yes mobilebuildmcp@2.7.1 --version` and its simulator inventory worked here. Its inspected tool inventory has no fold/pose setter. Updating that package alone does not provide hinge control. No global MCP configuration change is required for the commands below.

## Working native hinge control

`agent-device@0.21.20` sends a simulator HID hinge event and verifies the resulting angle with CoreDevice. It does not need Device Hub accessibility or host UI scripting. The upstream headless amendment supersedes its older Device Hub accessibility instructions.

First open an installed app to establish the session. A fold request without an active session was refused even when supplied a UDID:

```sh
npx --yes agent-device@0.21.20 open APP_BUNDLE_ID \
  --session duo-review --platform ios --udid SIMULATOR_UDID --foreground --json
npx --yes agent-device@0.21.20 fold open --session duo-review --json
npx --yes agent-device@0.21.20 fold half-open --session duo-review --json
npx --yes agent-device@0.21.20 fold closed --session duo-review --json
```

Replace both uppercase placeholders. Run mutations sequentially. A successful local readback was:

| Command | Measured hinge angle | Lit panel | App viewport observed by the native probe |
| --- | --- | --- | --- |
| `fold open` | 180 degrees | `LCD-1` / display 3 | 951 x 669 pt; division inactive |
| `fold half-open` | 130 degrees | `LCD-1` / display 3 | 951 x 669 pt; active vertical division |
| `fold closed` | 0 degrees | `LCD` / display 1 | 466 x 678 pt; no division |

The book-pose division measured x=455.5, width=40, height=669 pt, with 20 pt leading/trailing margins. These numbers describe this test device, not layout constants. Production layouts must use the native reserved-region frame and margins. Re-query app window geometry and accessibility elements after every pose change; old coordinates and references are stale. CoreDevice's native panel size (669 x 951 pt here) is not the oriented app viewport.

When finished, end the session without shutting down the simulator:

```sh
npx --yes agent-device@0.21.20 close --session duo-review --json
```

The hinge helper depends on private simulator HID behavior and the selected simulator SDK. Keep the version pinned and verify readback after toolchain updates. Do not substitute `simctl io screenConfig power`: switching display power does not change the actual hinge state.

With Xcode 27.2 (27B52) on 2026-12-14, `fold` still changed the pose but its angle readback failed with "CoreDevice reported no hinge angle sample". Confirm the pose from the lit display and the screenshot size (2853 x 2007 px inner, 1398 x 2034 px outer), and from the layout: in the book pose the player's two panes meet at the fold.

## Book, flat, and tabletop

**Flat** means fully open. **Book** means partially open with the hinge vertical in the app. **Tabletop** is the laptop-like pose with the lower half lying flat, the upper half raised, and the hinge horizontal. It is not a separate verified CLI preset: it needs a partial fold plus the corresponding physical quarter-turn.

`orientation portrait` and `orientation landscape-right` returned success here, but the live native probe still reported the same 951 x 669 pt viewport and active vertical division. Therefore automated tabletop rotation is **unverified**. Do not label a book capture as tabletop, or treat an orientation command's success message as proof. A tabletop check must observe an active horizontal division in the app and inspect the actual rendered controls. Use the simulator's physical rotation control when available, and retain this manual requirement until app-visible geometry confirms a working automation path.

The user's physical quarter-turn was verified on 2026-10-04: the native viewport became 669 x 951 pt, with an active horizontal division at y=455.5, height=40, width=669 pt, and 20 pt top/bottom margins. This proves the manual tabletop geometry; it does not prove an automated rotation command. Capture harnesses must preserve that orientation instead of setting landscape again during setup. Native arrangement views can then place primary and secondary content above and below the fold.

## Screenshots, video, and continuity evidence

Always name the lit display. On this simulator:

```sh
# Inner display: fully open or book.
xcrun simctl io SIMULATOR_UDID screenshot --display=3 inner.png
xcrun simctl io SIMULATOR_UDID recordVideo --codec=h264 --display=3 inner.mp4
# Outer display: closed.
xcrun simctl io SIMULATOR_UDID screenshot --display=1 outer.png
```

Stop `recordVideo` with SIGINT so the file is finalized. An implicit screenshot can capture the dark inner panel while closed and still exit successfully. Inspect actual image content and decode the video before delivering it. Use `uv run` for Python capture and validation helpers.

A single-panel recording can show a live flat/book transition, but does not prove a continuous inner/outer transition after the active panel switches. Record the correct panel(s) and disclose any recording gap. Verify a real passing test case and the final test suite, not just a zero exit code or a preparation screenshot. If a timed test has already ended, a later pose change cannot make its earlier video a continuity pass.

Distinguish these outcomes: a prepared state; saved state restored after reopening; an existing process reactivated after a pose change; and the same app staying foreground throughout a recorded fold. Assert visible content and interaction, not only an offscreen DOM title or a retained model identifier.

## Physical quarter-turn verification

On 2026-10-04 a scoped Xcode 27.1 XCTest set XCUIDevice.shared.orientation to landscapeLeft while the Duo was in Tabletop. Its real landscape-window expectation failed. The fresh native probe still reported viewport 669 x 951 and an active horizontal division at y=455.5, height 40, with top/bottom margins 20. Standard iPad XCTest orientation preparation passes; do not infer Duo physical rotation support from it. Native agent-device hinge changes remain verified. Use the Simulator's manual quarter-turn for Duo, then read native region geometry. This establishes the tested limitation of these current commands, not a claim that every future automation path is unavailable.

## App-specific checks

Verify artwork and playback controls in the expanded player. For playback continuity, use actual audio and assert that elapsed time advances across the pose change; stop playback after the check.

The player splits into a cover pane and a controls pane only where the display folds (`GeometryProxy.displayFolds`): the open Duo, flat or bent. An ordinary iPhone, an iPad, and the closed Duo's outer display get the resizable layout. Version 1.0.3 split every iPhone on iOS 27.1 or later, which pushed the AirPlay row off the bottom in portrait and left landscape with the cover alone, because a split shows only its primary view on a landscape phone. After any change to that gate, run `PlayerLayoutTests` on an iOS 27.1 or later simulator (on an earlier runtime the split never runs, so the tests pass whatever the gate does), and open the player on an ordinary iPhone in portrait and landscape as well as on the Duo closed, flat, and book.

The cover grids run under the vertical bar (`runsUnderVerticalBar()` in `Earmark/Views/Components/VerticalBar.swift`): the All Books grid, an author's page, and a series or folder page. The bar is read from the safe area as a phone's inset on one side only, so an ordinary iPhone (landscape insets both sides) and an iPad lay out as before. Under the bar the grid's minimum cover width drops from 150 to 126 (`minimumCover(usual:)`), which gives three columns on the closed Duo instead of two and six on the open Duo instead of five, with the gutter between the third and fourth centered on the fold. Text rows, page headers, pickers and the scan banner keep beside the bar (`clearOfVerticalBar()`). In the bar's column, what sits on or under a cover is held to the part of the cover beside the bar (`besideVerticalBar()`): the caption wraps there, so that column's titles get about 66 pt, the finished and now-playing badges move in from the corner, and the progress bar ends at the bar. At accessibility text sizes the grid stays beside the bar. Continue Listening already ran under the bar before this, and still does. After a change here, look at the closed and the open Duo with enough books that a row scrolls behind the bar's buttons, then at an ordinary iPhone in portrait and landscape and at an iPad, where nothing should move. `VerticalBarTests` covers what counts as the bar, the column counts, and how far a caption wraps.

Installed app bundle ID: `com.vanities.earmark`.

## Sources

Read the complete relevant Apple documents and upstream tool instructions when changing this workflow:

- [Apple: Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)
- [Apple: Configuring the environment of a simulated device](https://developer.apple.com/documentation/xcode/configuring-the-environment-of-a-simulated-device)
- [Apple: Interacting with your app in the iOS or iPadOS Simulator](https://developer.apple.com/documentation/xcode/interacting-with-your-app-in-the-ios-or-ipados-simulator)
- [MobileBuildMCP 2.7.0](https://github.com/getsentry/MobileBuildMCP/releases/tag/v2.7.0) and [2.7.1](https://github.com/getsentry/MobileBuildMCP/releases/tag/v2.7.1)
- [Agent Device foldable-panel ADR](https://github.com/callstack/agent-device/blob/main/docs/adr/0025-foldable-apple-panels.md), especially the 2026-09-22 headless amendment and the accepted quarter-turn evidence gap
