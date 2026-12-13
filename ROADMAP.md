# Window Factory roadmap

Version: 1.2
Updated: 2026-12-13

Build 84 is the source baseline. These are proposals and open checks. For shipped
behaviour, see the [usage guide](docs/usage.md) and [changelog](CHANGELOG.md).

## Under discussion — open an application on this desktop

On a desktop with a Safari window, bring that window forward. On an empty
desktop, open one Safari window here and reuse it on the next request.
Leave windows on other desktops where they are. Desktop switching stays
with macOS or the user's switcher, such as Debut.

The proposal is opt-in. Keep existing shortcuts, search and CLI defaults.
Start with Safari, Rex and Codex on two ordinary Spaces. Decide how to handle
repeated shortcuts, multiple local windows, hidden or minimised windows and
apps that reopen a previous session on launch.

Before enabling automatic creation, distinguish a confirmed absence from
an incomplete window list. Verify the exact focused window and original
Space after each operation. If the desktop changes or creation is uncertain,
stop and report what happened without issuing a second request.

## Feature candidates

| Area | First useful step | Further possibilities |
| --- | --- | --- |
| Layout management | Duplicate or update a saved layout. | Allow choosing Restore instead of Establish for a layout shortcut. |
| Layout editor | Adjust saved rectangles in the proportional preview. | Add and remove application slots. |
| Application state | Explore opt-in Safari URL, tab order and selected-tab restoration. | Reuse matching tabs, preserve unrelated tabs and investigate document or chat identity where supported. |
| Tiling | Save a split tree with a layout. | Independent sessions per desktop, restart recovery and direct split shortcuts. |
| Custom geometry | Define a named size or position and assign a shortcut. | Compose named geometries into cycles. |
| Application support | Verify additional [window creation adapters](docs/app-adapters.md). | Expand coverage where a reliable creation route exists. |
| Motion | Explore coordinated layout placement and tiling reflow. | Keep instant placement available and respect Reduce Motion. |
| Distribution | Prepare a notarised public build, current screenshots and setup instructions. | Check compatibility across macOS versions and evaluate automatic updates. |

## Open checks

- **Build 84 in daily use.** Try Tab+Shift+Left/Right on the physical keyboard
  with Debut running. Check when Send is preferable to Move and Follow, and
  confirm Tab+Left/Right still follows. Remaining live checks include CLI Send
  left and a layout shortcut surviving an app restart. See the
  [installed build results](CHANGELOG.md#installed-build-84-checks).
- **Move and follow.** A Rex window reached the destination but failed an
  eligibility check before focus was requested. Build 63 added diagnostics.
  If it recurs, inspect `status.lastSpaceMove` before the next move replaces
  the report. The cause remains unconfirmed.
- **Startup and system commands.** Verify quiet startup after a real login.
  Check Finder search and the viewers across Spaces. Test Sleep only during
  a planned sleep and wake cycle.
- **Tiling and layouts.** Check display changes, constrained windows and
  interrupted operations. Repeat Establish to check for duplicates when
  testing each additional application.

## Agent access

For each new operation, review [CLI coverage](CLI.md) alongside the UI.
Share the implementation, report structured results and errors, and update
capabilities, documentation and tests together. Keep permissions and Agent
access settings under user control.
