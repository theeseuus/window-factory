# Window Factory

Version: 1.17
Updated: 2026-12-15

<img src="Resources/WindowFactory.icon/Assets/WindowFactory.png" width="128" alt="Window Factory six-pane app icon">

A native macOS app for saving window layouts and working with windows across
Spaces. Built with Swift, AppKit and a small Objective-C system bridge.

- **Capture** the eligible windows on the current desktop as a named layout.
- **Restore** existing windows to a saved layout.
- **Establish** a layout on the current desktop. Reuse matching windows, create
  missing ones where supported and verify their positions without duplicating them.
- Use size/position cycles, directional focus, stash/restore, accordion and a
  desktop-grouped window switcher.
- Click a layout name to rename it. Record a shortcut on its row to establish
  it on the current desktop.
- Enable binary-tree tiling on the current desktop, resize splits, float/rejoin
  windows and restore their previous positions.
- Switch between **Applications** and **Layouts** in one window. Choose
  **Establish Layout…** in application search to go straight to your layouts.
- Use an optional same-user JSON CLI through the running app.
- Save improvements for later or send directly to a configured Codex project chat,
  with reusable connection setup, CLI parity, delivery receipts and outcome notes.

See the [roadmap](ROADMAP.md) for feature proposals and outstanding desktop checks.

## Getting started

This standalone repository is the maintained source for Window Factory.
Use this checkout for builds, updates, tests and CLI documentation. The
embedded Swift copy in the archived Hammerspoon project is historical.

There is no packaged public release yet. Build from source using Xcode's Apple
SDK/Swift compiler and asset compiler (including Icon Composer support), plus the
repository-pinned Node runtime through mise. Current live acceptance is on macOS
27; the bundle declares macOS 14 as its minimum, but that is not a claim of broad
private-API compatibility on every release.

```fish
mise install
mise run validate
mise run test
```

For a local development build with an explicit ad hoc signature:

```fish
env WINDOW_FACTORY_SIGNING_MODE=adhoc mise run build
```

For a stable Developer ID build, copy `signing.example.sh` to the ignored
`signing.local.sh`, fill in your own public signing identity/team and run
`mise run build`. Private key material never belongs in either file.
See [build and update safety](docs/building.md) before installing. The installer
requires Developer ID and refuses an update with a different designated
requirement; an ad hoc build cannot replace an existing stable installation.

Build output defaults to `~/.cache/window-factory/build/Window Factory.app`.
Layouts live in `~/.local/share/window-factory`; settings use the app's preference
domain. Moving the source checkout does not move that data or change permissions.

## Using Window Factory

Open the app and enable Accessibility in System Settings for capture and window
control. Some app creation adapters also need Automation permission. The app does
not grant these permissions itself. Screen Recording is not required for its
layout outlines or current switcher.

Use the menu-bar desktop badge to open the library, application search, tiling,
Settings or Keyboard Shortcuts. Shortcuts are configurable and the reference
window/menu hints follow the saved bindings. A hold-Tab-to-Hyper mapping is an
optional external keyboard setup, not a requirement or bundled remapper.

[Improvement requests](docs/improvements.md) describes the shared Improvements
module, this app’s integration and the visible agent handoff. [Usage and shortcut defaults](docs/usage.md) explains Restore versus Establish,
search/order/Space preview, direct controls and tiling. [CLI.md](CLI.md) describes
agent commands and the Settings access toggle. [App adapters](docs/app-adapters.md)
is the procedure for adding reviewed window-creation support.

For agent window control, start with [Find and resize a window](CLI.md#find-and-resize-a-window).
Run `window-factory geometry --help` for the full keyboard mapping or
`window-factory geometry --table` for your configured keys. The same `--table`
option on `status` and `windows` gives a short Terminal view. JSON remains the default.

## Boundaries and compatibility

Build 86 retires Send and Move and Follow after macOS 27.3 rejected window
relocation between Spaces. Use [Mission Control](docs/usage.md#moving-windows-between-desktops)
to move a window. The four former shortcut combinations are free to reassign.

Space inventory and cross-Space focus use private macOS capabilities.
Availability checks and live verification matter; a successful API call alone is
not proof that a window moved or focused. Unsupported contexts and interrupted
operations report failures rather than silently selecting another target.

App launch currently activates a running app; it can follow an existing window
to another Space. Use the explicit current-desktop new-window/layout operations
when creation here is intended. Browser URLs, document identity, terminal state,
selected chats, custom geometry editing and saved tiling trees are not restored.
Tiling owns one explicit desktop/display session and starts off.

Rex/Safari/Codex layout and tiling pilots and the direct controls were accepted
before this source split. Other apps, display topology changes, sign-in startup
and broader failure scenarios need their own live checks. Read the
[architecture and verification boundaries](docs/architecture.md).

## Related project and licence

The original Hammerspoon setup has been archived and is no longer a fallback.
Its historical source remains at
[window-management](https://github.com/theeseuus/window-management). This app does
not require that checkout or a Hammerspoon runtime to build or run. The original
comparison results are retained as frozen regression fixtures.

MIT licensed; see [LICENSE](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md).
[CHANGELOG.md](CHANGELOG.md) records this standalone source baseline.
