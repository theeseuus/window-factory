# Window Factory CLI

Version: 1.16
Updated: 2026-12-15

`scripts/window-factory` (or the installed binary with `--cli`) provides JSON access to the running app's layout, application, tiling and direct window operations.
Only the explicit `show-applications` and `show-layouts` commands bring the main
window forward. Inventory and operation commands remain headless. The CLI cannot
register shortcuts, start a second controller or grant permissions. Establish can open the requested target-app windows; macOS may still
request an adapter’s Automation permission if it has not already been granted.
Window operations still need
a logged-in macOS desktop session and the installed app's Accessibility access.

## Find and resize a window

Use `window-factory --help` to start. `window-factory geometry --help` lists every
geometry name and default key even when the app is closed. From this checkout
you can also read `man ./docs/window-factory.1`. The launcher alone does not
install a system manual.

With Agent access on, read the first two tables **one step at a time**. Replace
example display `1` and Space `42` with the active IDs from `status`, then choose
the exact window ID from `windows` in place of `7`. A Space ID can differ from
the desktop number in the menu bar. Stop if the target is ambiguous.

```fish
window-factory status --table
window-factory windows --display 1 --space 42 --table
window-factory geometry --table
```

To cycle one window through eighths, choose **one** direction per operation.

```fish
window-factory window --action geometry --window 7 --display 1 --space 42 --geometry eighthsNext --wait
window-factory window --action geometry --window 7 --display 1 --space 42 --geometry eighthsPrevious --wait
```

Look for `result.job.status` equal to `succeeded` and check `result.job.tools.windowID`
and `result.job.tools.frame`. Recheck `windows` if needed. Each new request advances
the cycle. If waiting times out, poll the job instead of repeating the command.

Build 85 adds the help topics, `geometry` query and optional `--table` rendering
for `status`, `windows` and `geometry`. Omit `--table` for structured JSON and
full frame precision. Errors remain JSON. Build 84 already accepts the example
mutations and the `status` and `windows` queries without `--table`.

## Enable or disable

Use **Settings → General → Agent access**. It defaults off. The CLI cannot turn
itself on. Off removes the listener, rejects new requests and cancels the active
CLI-owned job at the next cancellation check. Completed changes remain; disabling
access is not an undo. Normal hotkeys are independent; Hammerspoon is archived.
The preference persists across app restarts; quitting stops the listener.

The endpoint permits processes running as the current macOS user. It does not
identify a particular agent or distinguish agents from other same-user programs.
It is a Unix socket in `~/.cache/window-factory/agent/control.sock`, protected by
a private 0700 directory, 0600 socket, same-user peer checks and an exclusive
listener lock. There is no TCP listener. Requests/responses have a one-megabyte
limit, short transport timeouts and at most eight connected clients.

## Commands

| Command | Result |
| --- | --- |
| `status` | App instance ID, access state, Accessibility state, busy flag, active ordinary desktop/display IDs and visible frames |
| `capabilities` | Supported command names, `result.windowActions`, `result.geometryCommands` and current status |
| `geometry` | `result.geometryShortcuts` lists `name`, `title`, `defaultShortcut` and configured `shortcut`. `result.geometryShortcutsEnabled` reports the Settings toggle |
| `show-applications` | Show Applications in the shared window and return status |
| `show-layouts` | Show Layouts in the shared window and return status |
| `layouts` | Saved recipes and `result.layoutShortcuts` with `name`, `chord` and `active` for assigned layouts |
| `windows --display ID --space ID` | Eligible windows on that active desktop: IDs, process IDs, app identities and frames |
| `capture --name NAME --display ID --space ID` | Capture and save through the existing capture service/store; replacement requires `--replace` |
| `restore --name NAME --display ID --space ID` | Reuse the existing Coordinator to place matching windows |
| `establish --name NAME --display ID --space ID` | Reuse the same Coordinator and full app adapter registry to create missing windows and place the layout |
| `job --job UUID` | Job state, progress, result or error |
| `cancel --job UUID` | Request cancellation of that CLI job only |

The IDs are the native display/Space IDs returned by `status`, not the desktop
ordinal printed in the menu bar. Desktop-modifying requests require both IDs. Improvement record operations
are local data operations and take neither ID. A changed
or unavailable desktop produces `context_changed` and does not start an operation.
The existing engine continues checking its context during execution.

## Main window (build 77)

`status`, `capabilities` and both show commands return `result.status.mainWindow`.
It reports `section` (`applications` or `layouts`), `visible`, `key`, `minimized`
and `previewOpen`. Since build 78, `focusedSection` appears while the section
control has keyboard focus. It identifies what Space or Return would open.
`section` stays on the visible view until confirmation. Agents can use the
existing show commands to select a view directly without sending keystrokes.
A closed window retains the last section. Only the visible
section reports its selection through `selectedLayout`, `selectedBundleID`
(subject to the same exclusions as `apps`) or `layoutCommandSelected` for
**Establish Layout…**. Search text and unsaved capture names stay private.

Show commands target the current desktop, take no desktop IDs or `--wait`,
and return immediately with observed state. Focus may settle after activation.
They never toggle the window closed, launch an app or apply a layout. They return
`busy` during an operation, capture naming, shortcut recording or a modal dialog.
Use `apps`, `layouts`, `app-open`, `restore` or `establish` for headless work.

## Extended controls (build 46)

The command set now includes the following operations. Mutations use the same
tracked jobs, request-ID deduplication, access gate and busy protection as layouts.
They require explicit active display/Space IDs, including catalog mutations.

| Command | Target and result |
| --- | --- |
| `apps` | Installed app identities and running state; credential apps, Hammerspoon and Window Factory itself excluded |
| `app-open --bundle-id ID` | Activate/open an exact installed app through ApplicationLauncher; activation can follow its existing window to another Space |
| `new-window --bundle-id ID` | One reviewed adapter creation on the requested current desktop; app must already be running |
| `tiling-status` | Session target/state, selected/tiled/floating/parked IDs, split UUIDs/ratios, options, exclusions and undo availability |
| `tiling --action ACTION` | Enable/disable, pause/resume, select, float/rejoin, split edit, balance/swap, restore previous positions and gap/margin/axis options |
| `window --action ACTION --window ID` | Exact-window geometry, focus, stash/restore, adjacent-Space move-and-follow or send, and accordion |
| `layout-rename --name NAME --new-name NAME` | Rename and retain the row position and its shortcut |
| `layout-delete --name NAME --confirm` | Delete the layout and release its binding. The previous catalog preserves the recipe |
| `layout-order --names-json JSON` | Every current layout name exactly once |
| `layout-export` | Catalog in `result.tools.catalog`, order in `result.tools.names` |
| `layout-import --input FILE` | Client reads a raw Catalog JSON file and sends it inline; merge rejects conflicting replacements |

A layout shortcut establishes the named layout. Agents use the existing
`establish` command directly. Binding changes stay in the app. Catalog exports
omit bindings. An inline edit blocks competing mutations until it finishes.

Both `window --action send-space` and `window --action move-space` require
`--window ID --display ID --space ID` and `--direction -1` (left) or
`--direction 1` (right). They focus and verify the exact source window first.
Send leaves the original desktop active. Move follows and restores focus.
On success, `result.job.tools` includes `sourceSpace`, `destinationSpace`,
`windowID`, `display`, `followed` and the final active `space`. On failure,
inspect the current window inventory and move diagnostics before retrying.

## Geometry and shortcut parity

All 19 geometry commands use the same operations as the keyboard. The CLI
targets an exact eligible window on the active desktop. The keyboard targets
the focused window. Both float a tiled window before manual placement.
Remapping or disabling the hotkeys leaves the CLI names unchanged.

Use the exact case-sensitive name after `--geometry`. ⌃ Control, ⌥ Option,
⇧ Shift, ⌘ Command, ↩ Return. On a keyboard mapped to hold Tab for ⌃⌥⌘,
Tab+8 runs `eighthsNext` and Tab+Shift+8 runs `eighthsPrevious` by default.

| Name | Default | Action |
| --- | --- | --- |
| `sizeNext` | `⌃⌥⌘ −` | Next size |
| `sizePrevious` | `⌃⌥⇧⌘ −` | Previous size |
| `positionNext` | `⌃⌥⌘ =` | Next position |
| `positionPrevious` | `⌃⌥⇧⌘ =` | Previous position |
| `halvesNext` | `⌃⌥⌘ 2` | Next half |
| `halvesPrevious` | `⌃⌥⇧⌘ 2` | Previous half |
| `thirdsNext` | `⌃⌥⌘ 3` | Next third |
| `thirdsPrevious` | `⌃⌥⇧⌘ 3` | Previous third |
| `quartersNext` | `⌃⌥⌘ 4` | Next quarter |
| `quartersPrevious` | `⌃⌥⇧⌘ 4` | Previous quarter |
| `eighthsNext` | `⌃⌥⌘ 8` | Next eighth |
| `eighthsPrevious` | `⌃⌥⇧⌘ 8` | Previous eighth |
| `centeredHalf` | `⌃⌥⌘ ↑` | Save frame and centre at half width |
| `restoreFrame` | `⌃⌥⌘ ↓` | Restore saved frame or use fallback |
| `centerHorizontally` | `⌃⌥⌘ ↩` | Centre without resizing |
| `narrower` | `⌃⌥⌘ [` | Narrower |
| `wider` | `⌃⌥⌘ ]` | Wider |
| `maximize` | `⌃⌥⇧⌘ ↩` | Maximize |
| `minimize` | `⌃⌥⌘ D` | Minimize |

An eighth is one cell of a 4 × 2 grid. A fresh forward cycle starts at
top left and proceeds clockwise. Reverse starts at bottom left. Halves,
thirds, quarters and eighths share a per-window position index. `eighth`,
`one-eighth` and `oneEighth` lack a direction and return `invalid_geometry`
before dispatch.

## Other shortcut actions

`window --action focus` takes the exact target ID. Directional focus and the
interactive switcher have no direct CLI equivalents. Use `app-open` for
activation and `new-window` for reviewed creation. App hide toggling and
System Commands are outside this interface.

Stash is explicit/idempotent rather than a toggle; `status.stashedWindowIDs`
identifies saved stashes for `restore-stash` even if offscreen.

Tiling actions `select`, `float`, `rejoin`, `swap` require `--window ID`.
`split` requires `--split UUID` plus `--ratio 0.15...0.85` and/or
`--axis columns|rows`. `options` requires at least one of `--gap 0...48`,
`--margin 0...48`, `--axis columns|rows`. Other actions take no window ID.
Tiling operations have a bounded
settlement wait and pause on cancellation/timeout. The session must belong to
the requested desktop. Status reports cached `observedFrame` alongside
`plannedFrame`; use `windows` for a fresh live inventory. New-window completion
confirms creation, not completion of the subsequently scheduled tiling reflow.

New tool jobs place their result in `result.job.tools`; read-only tool queries use
`result.tools`. The original layout recipe/receipt fields remain unchanged.
Import accepts Catalog JSON, not the full export response envelope. It never asks
the app to read an arbitrary filesystem path. Export does not write files.

Preferences, shortcut editing, permission grants, arbitrary scripts, interactive
switcher driving and application-state capture remain outside the agent API.
Tiling exclusions are inspectable; edit them through Settings. Use explicit focus
rather than simulating the switcher. Existing working keyboard paths are shared,
not duplicated. Broader live mutation acceptance remains a separate desktop pilot;
fixture checks are not proof of all installed app/Space scenarios.

## Practical use

Run the installed app normally and enable Agent access. From this checkout, use
`./scripts/window-factory status`; the examples below use `window-factory` as the
launcher name if you have added it to your PATH:

```fish
window-factory --help
window-factory status
window-factory capabilities
window-factory layouts
```

Choose the intended display/Space IDs from status. These numbers are examples;
replace them with the actual current IDs before running a layout operation:

```fish
set wf_display 1
set wf_space 42
window-factory windows --display $wf_display --space $wf_space
window-factory capture --name 'Agent layout' --display $wf_display --space $wf_space --wait
window-factory restore --name 'Agent layout' --display $wf_display --space $wf_space --wait
window-factory establish --name 'Agent layout' --display $wf_display --space $wf_space --wait
```

Without `--wait`, mutations return an accepted/running job immediately. `--wait`
polls for up to 60 seconds; `--wait-seconds N` accepts 1–300 seconds instead.
Waiting expiry or a broken connection does not undo or automatically retry a
mutation. The last known job is included when polling is interrupted. Inspect it:

```fish
set wf_job 'returned-job-uuid'
window-factory job --job $wf_job
window-factory cancel --job $wf_job --wait
```

A `busy` response rejects a mutation rather than queuing it. The app's frozen
capture, layout task, modal dialog, direct-controller tasks and open switcher
block a new CLI mutation. CLI layout jobs occupy the existing library task slot,
so the working controls retain their normal workspace-busy protection.

## Results, retrying and recovery

Responses use `version`, `requestID`, `instanceID`, `ok`, `code`, `result` and
`error`. Dates are ISO 8601. `ok` describes the request/query, not an unfinished
operation. Inspect `result.job.status`: `running`, `succeeded`, `partial`,
`failed` or `cancelled`. Layout receipts retain the existing `placed`, `created`,
`reused`, `missing`, `extras` and `failures` fields. A cancellation/error can have
completed side effects; `sideEffectsPossible` is deliberately conservative.

The CLI exits 0 for a successful query/accepted request or a completed successful
job, 1 for a rejected request or a partial/failed/cancelled/wait-expired job, and
2 for local argument/transport failures. By default, stdout carries one JSON
object. Help and successful `--table` views use plain text. No raw requests or
window inventories are logged.

Each invocation creates a request UUID. `--request-id UUID` makes it explicit:
identical modifying requests return the same job in the same app session;
changed arguments with that ID are rejected. The last 100 jobs are retained in
memory. Older executed request IDs remain tombstoned, so they return
`result_expired` rather than running twice. After 4096 modifying requests the
session refuses new ones until restart. No job history is persisted to disk.

Use `--instance UUID` from status to bind a request to the observed app session.
An app restart changes the instance ID and loses in-memory jobs/deduplication.
Never blindly resubmit after an uncertain outcome or app restart: inspect current
windows/layouts and reconcile first. No command silently retries application
window creation; the accepted Coordinator's existing rules apply.

## Ownership and testing

The app bundle contains the CLI entry point (`WindowFactory --cli ...`). The
repository launcher `scripts/window-factory` calls that installed entry point;
a personal PATH wrapper is optional. The app owns permissions, the access
preference, catalog, socket and ephemeral jobs.

The agent test suite uses the real socket transport and an injected operation
backend in temporary private directories. It covers permissions, duplicate
listeners, disabled access, argument/context/instance validation, request IDs,
busy rejection, structured receipts/partial results, capture replacement,
cancellation and disabling access mid-job. It checks all geometry names against
the keyboard definitions, this reference and the help output, then routes each
through a fixture job. It does not move desktop windows or
claim live app creation compatibility. Installed-app read-only and layout pilots
are scoped separately in [architecture and evidence](docs/architecture.md).

## Space-move diagnostics

After a Send or Move and Follow attempt, `status` and `capabilities` include an optional
`result.status.lastSpaceMove` report. It is absent before the first attempt and
resets when the app restarts. It describes the latest shortcut or agent attempt;
a later move replaces it. Rejected busy CLI jobs do not replace the active report.

The `followRequested` flag distinguishes the two commands even when a move fails before dispatch.
The report identifies the app by bundle ID/version and the exact window/process,
display and Space IDs. It includes phase timings, move/follow dispatch results,
last observed membership/visibility, focus-request statuses and observations,
input-counter deltas (key down, left/right/other mouse down), ignored repeat-move
requests and the final outcome/detail. `failedCheck` categorizes input,
eligibility, topology or pre-move focus guards where available. A phase tells
where the operation stopped, not the underlying app-specific cause.

Report schema 2 also includes `inputObserverAvailable`, up to eight `inputEvents`
with elapsed milliseconds, source PID, Quartz source-state ID, move-shortcut
classification and autorepeat, plus `unattributedKeyboardDelta`. PID zero or a
source-state value alone does not identify physical hardware or prove which
remapper generated an event. Resolve a live nonzero PID separately if needed.
No key codes, typed characters or modifier values are retained.

Report schema 3 adds optional `eligibilityFailure` for a `window_eligibility`
stop. Its `check` identifies the first failed condition: `workspaceAvailable`,
`appIdentity`, `appVisible`, `windowIdentity`, `standardWindow`, `notMinimized`
or `notFullscreen`. Native window-ID and AX attribute reads include `axStatus`;
the ID read also includes `observedWindowID`, and boolean reads include
`observedBool` when available. A failed subrole read is distinguishable from a
successful read that reports a nonstandard window. No raw subrole strings or
extra desktop inventory are retained. Checks keep their existing order and stop
at the first failure; the report does not resample or relax a failed guard.
Optional minimized/fullscreen attributes retain the existing behavior when
unavailable. This evidence identifies the stopping condition, not necessarily
its underlying cause. Older reports cannot reveal that condition retroactively.

A listen-only event tap exists only during each move, then is removed. It neither
consumes nor synthesizes input. Pointer presses and observed non-move keys still
cancel. Configured move shortcuts (including repeats) do not cancel the active
move; they do not queue another move. Before dispatch, an unexplained key-count
change still cancels. After dispatch, a counter-only keyboard change does not
strand the window: follow and focus can finish while all existing exact-window,
eligibility, topology, membership, desktop-context and pointer guards remain.
If the event observer is unavailable or disabled, the original conservative
keyboard-counter check remains in effect; no permission is requested by the CLI.
The same policy applies to keyboard and agent requests.

There is no disk history, background polling, window title or document path in
the report. Inspect it before another move; do not blindly retry a failed move
because its first stage may already have completed.


## Improvement requests and direct Codex connection

The running app owns the request catalog, setup and dispatch for both UI and CLI.
Codex desktop must be running. These commands need no display/Space or --wait.
Desktop/setup calls have a bounded 45-second client response timeout. Source is
configured once with improvement-agent --repository; direct destination setup
selects actual server project/chat IDs, not folder labels or legacy sidebar IDs.
The provider context is desktop/default, separate from codex-ai/codex-dev.

| Command | Behavior |
| --- | --- |
| `improvement-codex-projects` | List actual Codex server projects and repository roots. |
| `improvement-codex-chats --codex-project SERVER_UUID` | List assigned chats and clearly marked legacy/unfiled chats matching the project's roots. |
| `improvement-connect --codex-project SERVER_UUID --thread CHAT_UUID [--confirm]` | Verify and persist the chosen destination. --confirm explicitly assigns an unfiled chat; a chat belonging to another project is rejected. |
| `improvement-disconnect` | Reset direct setup for future sends. Existing request destinations and links remain. |
| `improvement-codex-create-project --name NAME --repository PATH --request-id UUID` | Currently returns `codex_creation_unavailable` before provider mutation. Create the initial project in Codex, then list/select it. |
| `improvement-create-project --destination NEW_FOLDER --request-id UUID` | Create an absent local folder and initialize Git through the owner tool. Does not itself register a provider project, commit or publish. |
| `improvement-codex-new-chat --codex-project SERVER_UUID --repository ROOT --request-id UUID` | Currently returns `codex_creation_unavailable` before provider mutation. Create the initial chat in Codex; historical receipts are verified before reuse and never silently recreated. |
| `improvement-submit --text TEXT [--context TEXT] [--request-id UUID]` | Save only, with the original version/build and text. |
| `improvement-send --improvement UUID [--request-id UUID]` | Send to the saved verified destination, opening only that exact chat. Return an accepted chat/turn/message receipt; use no clipboard or second Send. |
| `improvements [--improvement UUID | --offset N]` | Read a complete record or visible summaries (100/page). Direct reads include removed notes for callbacks/recovery. |
| `improvement-remove --improvement UUID --confirm` | Hide a local note while retaining original/history and late callbacks. Does not delete chats or cancel work. |
| `improvement-link --improvement UUID --handoff UUID --thread UUID` | Agent callback links its genuine chat. A direct request must match the selected chat; multiple direct requests may use one chosen chat. |
| `improvement-update --improvement UUID --revision N --state STATE --note TEXT [--target-build N]` | Append an idempotent revision-checked outcome. Revision is updates.count. |
| `improvement-agent [--repository PATH] [--destination PATH|app]` | Read configuration or set the origin/manual fallback folder. Changing the origin or manual destination clears direct setup. |
| `improvement-prepare --improvement UUID` / `improvement-open --improvement UUID` | Legacy manual clipboard preparation/open; retained for compatibility, not used by normal direct Send. |

Use --request-id UUID for stable write IDs; preserve every ID and payload during
retries. A direct request's delivery field records destination, stable messageID,
phase and accepted receipt. A write-ahead submitting/unconfirmed state is never
blindly retried after restart. If the actual chat links back, that callback proves
arrival even when the transport receipt was lost. Check the chat and original
record rather than creating duplicate requests to work around uncertainty.

Sending a second improvement to a chat with running/unconfirmed work reports
codex_chat_busy. Removed running notes still protect that chat. Disconnect or
connection changes affect future requests; they do not retarget existing attempts.

New project/chat creation and explicit legacy assignment are fixture-tested;
desktop sidebar visibility is a separate live acceptance check. An unavailable
chat owner/runtime, unsupported protocol, project mismatch, missing setup or
unconfirmed delivery returns a structured error. There is no daemon, GUI click
simulation, account/config request or credential inspection. Normal approval
handling applies to the agent's same-user app callbacks.

Background improvement-dispatch remains disabled. Legacy worker receipts can be
reconciled but never restart a worker. Request text is bounded to 8,000 UTF-8 bytes,
context to 1,000 and notes to 8,000. Implemented requires a positive target build.
The installed app's absolute callback command works from separate projects;
completion remains distinct from installation and owner acceptance.
