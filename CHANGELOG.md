# Source baseline

## 2026-12-15 — Retire cross-desktop window moves, build 86

- Removed Send and Move and Follow from the app, Settings and Keyboard Shortcuts.
  Hyper+Left/Right and Hyper+Shift+Left/Right are available for reassignment.
  Existing overrides for other commands still load.
- Removed the CLI actions `send-space` and `move-space`, the direction argument
  and the last-move report. Desktop inventory, the menu-bar badge, window
  switching and native desktop navigation are unchanged.
- On macOS 27.3 (26C62), WindowManager rejected the relocation operation for
  both keyboard and CLI requests. An isolated Mission Control experiment moved
  disposable windows to the right, but could not reliably identify the return
  drag target. No simulated-drag fallback ships. Use Mission Control manually.
- Verified after a background restart on macOS 27.3 that all four released
  shortcuts could be registered and immediately unregistered. CLI capabilities
  listed the five remaining window actions. Layouts, layout shortcuts and all
  19 geometry bindings matched the pre-update checks. Debut stayed running.

## 2026-12-15 — CLI discovery, build 85

- Put finding a window, targeting it and checking the result first in help.
  Move the detailed improvement commands to `improvements --help`.
- List all 19 geometry names in capabilities and show their default keys in
  offline help. The read-only `geometry` command reports configured bindings.
  Invalid geometry requests explain the one-eighth cycle and point to help.
- Add optional `--table` output for status, windows and geometry, plus a
  reference manual in the source tree.

## 2026-12-13 — Layout editing and Send, build 84

- Rename layouts and record local Establish shortcuts inline. Keep row order
  and shortcut assignments when renaming from the library or the agent CLI.
- Send a window left or right without following it. Show both commands in
  Spaces settings and Keyboard Shortcuts. Expose Send, movement receipts
  and layout shortcut state to agents.
- Group the desktop badge menu by navigation, actions, settings and help,
  with Quit at the bottom.

### Installed build 84 checks

- In a disposable catalog, clicking the name started editing. Escape cancelled
  the rename and Return saved it. The shortcut recorder accepted Escape to
  cancel and Delete to clear the binding without deleting the layout.
- Keyboard Shortcuts displayed the recorded binding and both Send commands.
  Establish placed the test window at the expected frame. A second press
  reused the same window ID and frame without creating a duplicate.
- With Debut running, macOS System Events sent the configured Hyper+Shift+Left
  and Hyper+Shift+Right chords. Separate test windows reached desktops 1 and 3
  while desktop 2 stayed active. The agent CLI also sent a window right.
  Independent membership checks confirmed each destination, and the movement
  reports showed no follow request or dispatch.
- After testing, both original catalog files matched their pre-test hashes.
  Layout order and control preferences matched, and Accessibility and Agent
  access remained enabled.

## 2026-12-13 — Glacier app icon, build 83

- Use the standard macOS icon for Finder and both Dock states. Replace
  the black background with Glacier and remove the custom running tile.
  The six panes, Dock visibility setting and Dock menu are unchanged.

## 2026-12-13 — Running Dock icon, build 82

- Enlarge the black background in the running app's Dock tile. Keep the
  six-pane drawing at its original scale and the Finder icon unchanged.
- Verified the installed tile at normal Dock size. Its black face spans
  35 pixels beside a 33-pixel neighbouring icon on the test display.
  The Finder master and packaged ICNS match build 81 byte for byte.

## 2026-12-13 — Establish label, build 81

- Shorten the library button, Layout menu and right-click action to Establish.
  Command-Return and the CLI still establish the layout on the current desktop.

## 2026-12-13 — Dock contrast and Capture label, build 80

- Use opaque black to the edge of the app icon. Retain the system mask and
  the original six blue panes.
- Show Capture without an ellipsis in the Layout menu and library footer.
  Command-N and the layout naming step are unchanged.

## 2026-12-13 — Settings sidebar and layout icon, build 79

- Navigate Settings with a sidebar and arrow keys. Keep Shortcut Reference
  available at the top of each pane. Group General into Startup, Appearance
  and Access, with a direct link from the Accessibility status.
- Share the six-pane layout between the graphite app icon and the Tiling
  symbol. Keep the menu-bar desktop number, shortcuts and CLI unchanged.
- Checked all six panes offscreen in light and dark appearances, including
  navigation and sizing. The signed build has not had a live desktop trial.

## 2026-12-12 — keyboard section navigation, build 78

- Tab from search or results now focuses the other section. Route Space,
  Return and keypad Enter to that target before handling list shortcuts.
  Keep Quick Look and Restore available from the layout list.
- Report the pending keyboard destination separately from the visible section
  in CLI status. Update the shortcut reference and usage guide.
- Verified both directions on the installed app with synthetic keystrokes,
  including left/right targeting, search focus and Quick Look dismissal.
  No layout was applied and no target app was launched.

## 2026-12-12 — shared Applications and Layouts window, build 77

- Keep search and layout management in one window so returning to Applications
  leaves no second window behind. Move Capture beside Restore and Establish here.
- Preserve the layout selection and filter. A shortcut for the other section
  switches views, while repeating the focused section’s shortcut closes it.
- Add explicit CLI show commands and report the active section and selection
  through status. Existing inventory and layout operations remain headless.
- Verified on the installed build with synthetic Command+Space and Hyper+R,
  segment clicks, Establish Layout navigation, Quick Look, Escape and CLI
  navigation. No target application was launched and no layout was applied.

## 2026-11-02 — truthful desktop creation boundary, build 72

- Keep verified direct existing-chat delivery and callbacks in UI and CLI.
- Remove unverified creation actions from connection setup; explain the one-time
  initial project/chat setup in Codex and refresh. Provider creation commands now
  report unavailable before external side effects.
- Verify historical creation receipts before reuse; never recreate a lost chat.
- Update the shared snapshot and regress unavailable creation and stale receipts.

## 2026-11-02 — project-create CLI validation, build 71

Permit the provider project-create command's name through the generic name gate;
other non-layout commands still reject layout names. Add a command-level provider
creation regression. The isolated live creation pilot found this before a Codex
project was created; keep its original operation IDs when resuming the pilot.


## 2026-11-01 — direct desktop project/chat connection, build 70

Connect Improvements to actual Codex desktop projects and coding chats through
one shared UI/CLI backend. Persist setup, support explicit unfiled-chat assignment,
project/empty-chat creation, direct Send and exact chat/turn receipts. Keep a
write-ahead delivery journal and never automatically repeat unconfirmed sends.
Reuse a chosen chat sequentially; prevent interruption of another in-flight or
uncertain improvement. Remove stale notes from the list while preserving history
and late callbacks. Keep existing requests and legacy CLI preparation compatible.

The connector's bounded desktop-context proof listed real projects and delivered
a no-code marker to an existing desktop chat without clipboard or a second Send.
Project/chat sidebar visibility and consumer outcome callbacks need live checks.
Remove a redundant Foundation wait from local folder creation after a fixture
sample demonstrated a run-loop stall. Keep process deadlines bounded.


## 2026-11-01 — explicit manual project handoff, build 69

Adopt the owner-selected prepare/copy, choose/create project in Codex, paste/send
workflow. Destination defaults to the app project, with existing-folder selection
and a create dialog offering an existing repository or separate local folder/Git
repository. Keep callback tokens stable; opening failure leaves copied tokens
usable. Copied callbacks use the installed app executable across destinations.
Separate-program outcomes are not described as installed in the origin app.
UI and CLI share preparation, selection and bounded, non-overwriting project
creation; partial failures are preserved. Automatic project/prompt URL delivery
and background dispatch are not used by the normal action.


## 2026-11-01 — inspect the running handoff route, build 68

Return non-content route diagnostics for new handoffs: running build, destination
fields, query order, encoded size and exact URL digest. Reopening an existing chat
omits new-route diagnostics. This isolates the app-generated URL from desktop
composer and execution-context behavior; it does not claim routing acceptance.


## 2026-11-01 — verified desktop URL representation, build 67

Emit routing fields before the prompt and use strict RFC 3986 component encoding,
matching the successful full preview byte-for-byte. Preserve explicit project
binding, existing requests and callbacks. URL fixtures verify reserved characters
and the native integration checks the selected project separately.
Subsequent live verification failed after Send: the composer showed the correct
project, but the coding task retained the previous repository. A separate native
project-creation control passed and delivered callbacks; the external deep-link
route is not accepted as fixed.


## 2026-11-01 — bind the saved Codex project, build 66

The build-65 live pilot opened a coding chat but retained the previously selected
Improvements repository. Explicit saved-project ID preview selected Window Factory
correctly. Require that binding for new handoffs, configure it through the existing
CLI, preserve it for the same repository and clear it when repositories change.
Missing bindings open no composer; existing linked chats and history remain usable.


## 2026-11-01 — explicit Codex routing, build 65

Update the pinned Improvements module to request Codex mode explicitly when
preparing a repository chat. Preserve request IDs/history and final Send in Codex.
The prompt checks workspace and saved-project membership before linking; a
ChatGPT intermediary or generated projectless workspace is a routing failure.


## 2026-11-01 — present requested windows above the picker, build 64

Applications and Improve Window Factory now read the same keep-on-top preference
as the layout library when opened. A floating picker previously obscured these
normal-level windows even after their make-key-and-order-front request. Matching
the library's level lets the requested window come forward, consistent with
Settings and Keyboard Shortcuts. Reopening also restores normal level after the
preference is disabled.

AppKit regressions check the library and both requested windows with keep-on-top
off, on and off again, using isolated preferences and no displayed windows.
Source validation, the full native suite (including 410 panel assertions) and an
explicitly ad hoc signed build 64 passed; the bundle signature was verified.
Live window ordering still needs an owner check after installation; this change
does not claim that desktop acceptance from fixture results.

## 2026-11-01 — precise Space-move eligibility diagnostics, build 63

A captured build-60 Rex move reached destination membership and dispatched follow,
then stopped at the combined eligibility guard before any focus request, with no
new input detected. That report cannot identify which eligibility condition
failed. Chrome being foreground on the destination is not itself an eligibility
condition; the destination-app correlation remains unproven.

Schema 3 now records the first failed eligibility condition and native read status
where applicable, including the observed ID for exact-window failures. The HUD
error also names the condition. Checks preserve their ordering, short circuit,
optional-attribute behavior and cancellation policy. No automatic retries,
additional live observers or changes to focus/movement behavior are introduced.
The bridge exposes the existing window-ID read status without changing callers
that use the zero-on-failure helper. This is diagnostic instrumentation, not a
confirmed fix; installation and a new owner-controlled occurrence are needed to
identify the Rex failure.

Source validation (including pinned-module integrity), the full native suite
(including 107 Space-movement assertions) and an explicitly ad hoc signed local
build passed. The regressions cover first-failure attribution, short-circuit read
ordering, native-error retention, serialization and older-report compatibility.
No installation, restart or live Space move was performed.

## 2026-11-01 — normal approval retry in handoff prompts, build 60

A real desktop handoff reached the correct repository but stopped when the tool
sandbox blocked local callback IPC (transport_error, errno 1). The same chat linked
and continued after an owner-authorized normal-approval retry; no permission
grants or product code were changed by that retry.

Future prepared prompts now direct the agent to request normal tool approval and
retry the same local callback once, including request reads and outcome notes.
A review rejection or failed approved retry still stops product work before an
unconfirmed link; no identity/grant changes or bypasses are authorized. Stable
write IDs prevent duplicate notes. The prompt also defines the numeric revision
as the updates-array length rather than an event UUID. The callback API, stored
requests and Space-move implementation are unchanged.

Source validation, the full native suite (including 37 handoff assertions) and
the signed build passed. Prompt regressions check bounded review-before-stop
ordering, successful-link gating, unchanged grant boundaries, callback delivery
reporting and numeric revision guidance. Model adherence to future prompts still
depends on the coding chat; no approval bypass is implemented.

## 2026-11-01 — visible Codex handoff and linked outcomes, build 59

Adds Open in Codex and Open selected in Codex: requests open the documented
workspace/composer link, and the owner presses Send in Codex to begin. This
replaces the background runner as the normal route. The prepared prompt links
the current chat back through improvement-link before product work, then records
progress/outcomes through the existing update API. Open chat returns to that
conversation, including after completion.

Opening a composer is labelled Ready in Codex — press Send; it does not claim
work has started. Chat links and original wording survive app restarts. Failed
opens preserve requests, duplicate/conflicting links are guarded, and old run
history/receipts remain readable. The old dispatch command fails explicitly.
Space-move implementation is unchanged. See the pilot guide for the bounded
desktop integration evidence and the owner-selected extra Send step.

Source validation, the full native suite (including 34 visible-handoff and seven
historical-recovery assertions), and the signed build passed. Fixtures cover URL
encoding, draft/save behavior, linking, duplicate/conflicting callbacks, persistence
and outcome notes. Synthetic desktop project chats were created/completed/opened
without product work. These checks do not establish acceptance of a real feature
implementation or resolution of the intermittent Space-focus report.

## 2026-11-01 — explicit save or immediate agent dispatch, build 58

Replaces the ambiguous Send request action with Save for later and Send to agent
now. Saved requests can also be sent later. The owner-selected codex-ai subscription
runner starts in the configured Window Factory repository with its default model,
normal instructions, sandbox and approval review. The app tracks starting/running
state and reconciles structured results automatically, including across app restarts.

A dirty repository, active agent, failed launch or interrupted worker leaves the
request saved with an honest outcome; the backlog is never dispatched automatically.
The worker verifies a new clean signed local commit before accepting implementation.
Installation/publication remain owner actions. Request storage and the Codex adapter
are separate owners for later Claude/local backend work. Build 55's Space-move
implementation remains unchanged.

Source validation, the full native suite (37 request and 35 dispatch assertions)
and the signed build passed. Native button tests distinguish Save, Send now and
Send selected; lifecycle checks cover retries, interruption and invalid outcomes.
A real codex-ai launch returned a session ID and structured receipt using only a
generated synthetic repository, including a minimal GUI-style PATH. No saved
product request was dispatched by validation. Real feature implementation through
the new route remains for owner acceptance.

## 2026-11-01 — improvement-request pilot, build 57

Adds Improve this app in the application and menu-bar menus, with a quick request
form, reviewable view context and local history. Original wording and append-only
outcomes persist beside the layout catalog. A copy action supports an immediate
development-chat handoff; no background worker is configured. Shared CLI commands
list, read, submit and update requests with durable retry handling and revision
checks. Implemented requests await their target build until that build is running.

The pilot omits screenshots and automatic diagnostics. Existing permission and
Agent access ownership remain; request records do not need Accessibility or a
desktop mutation job. See [the pilot workflow](docs/improvements.md).

Source validation, the full native fixture suite (including 37 improvement-request
assertions), and the signed build passed. Build 57 was installed through the
verified installer; layout/previous-layout bytes and preferences were unchanged,
Accessibility and Agent access remained enabled, and the running app advertised
the three new commands and returned an empty request history. Two distinct
installer backups were retained. Real request usefulness and interaction remain
for owner use; fixture checks do not establish those outcomes.

## 2026-10-31 — quiet login/session startup, build 56

Login/service launch markers are recognised by their documented presence and
property-data forms. Restored-session open and reopen events also stay quiet;
ordinary deliberate launches/reopens still show the library. This does not change
login registration, Dock visibility, shortcuts, the agent API or build 55's
Space-move correction.

Validation, signed build and the full fixture suite passed, including real
AppleEvent-descriptor fixtures for login/service, restore yes/no and normal
launch/reopen cases. Installed background startup was verified with no visible
app windows and no foreground activation; layouts/preferences and Accessibility/
Agent access were preserved. A real reboot/login confirmation remains pending.

## 2026-10-31 — Emacs Space-move cancellation, build 55

The shared keyboard/agent move-and-follow controller now classifies input during
an attempt instead of treating every session-wide key-down counter increment as
intentional cancellation after dispatch. Matching move shortcuts do not interrupt
or queue another move. Observed other keys and pointer presses still cancel;
exact-window, desktop, membership and focus checks remain. If the scoped observer
is unavailable, the original conservative keyboard-counter guard remains.
CLI status exposes bounded event-origin metadata through diagnostic report schema
2; see [the CLI contract](CLI.md#space-move-diagnostics).

On macOS 27.2 with Emacs 32.0.50, the owner confirmed one ordinary-window keyboard
move followed and retained focus. Build 55 independently verified destination
membership/visibility and six consecutive foreground-focus samples in 516 ms.
The global key-down counter increased by one, while the available scoped observer
recorded no key-down event during the attempt. This supports delayed accounting
of the initiating shortcut, but does not identify its producer or prove that
mechanism. Earlier build-54 reports showed cancellation on a one-count increment
both before follow and during focus restoration. Four sequential CLI moves on
build 54 completed a two-desktop outward/return trip with focus and original
frame preserved, without input-counter changes.

Validation, signed build and the full fixture suite passed, including 83
Space-movement and 83 agent CLI assertions. Layouts/settings and existing
Accessibility/Agent access were preserved through installation. This is a scoped
Emacs acceptance result, not broad regression acceptance of every control or a
claim that all intermittent Space/focus issues are resolved. Hammerspoon remains
archived.

## 2026-10-26 — standalone Window Factory repository

Initial standalone source export of the accepted 0.2.0/build 48 application.
Includes layouts, direct controls, native Space operations, configurable shortcuts,
application search/launching, binary-tree tiling, same-user CLI and the sculpted
blue native icon. The bundle/data identities remain stable across the source move.

The inherited desktop pilots covered Rex/Safari/Codex and the adopted controller
commands; broader system/app scenarios remain scoped verification work. The split
keeps runtime algorithms and adapter data, freezes independent legacy test cases,
removes external Hammerspoon build dependencies and keeps machine signing selection
local. No installed app, permission grant or user catalog is migrated by this export.
