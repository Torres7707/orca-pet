# orca-pet spec

## Problem Statement

The owner runs many Orca agents at once. When one stops to ask for permission or input, nothing outside Orca tells them, so the agent sits idle until the owner happens to look at Orca. They want a glanceable signal on the desktop that shows how many agents are waiting and takes them to a waiting agent in one click.

## Solution

A small always-on-top desktop pet for macOS: an original chubby orange tabby cat (橘猫) that sits in the bottom-right corner of the screen.

- Nothing waiting: the cat naps (eyes closed, slow breathing, floating "z").
- One or more agents waiting: the cat wakes, holds up a small sign with the count and bounces.
- Orca unreachable or the `orca` CLI missing: the cat is greyed out and its sign shows "?". Its left-click menu says why and what to do next.
- Left-click: a menu lists the waiting agents. Choosing one asks Orca to show that agent.
- Right-click: a menu with "登录时启动 / Launch at login", "暂停 30 分钟 / Snooze 30 min", "暂停 1 小时 / Snooze 1 hour" and "退出 / Quit".
- Snoozed: the cat is hidden and a small menu bar item shows the time left and "恢复 / Resume" until the snooze ends.
- Drag: moves the cat; the position is remembered across launches.

The pet is read-only toward Orca. It reads status and asks Orca to show a tab. It never approves or answers prompts.

## User Stories

1. As the owner, I want the cat to nap when no agent is waiting, so that it stays out of my way.
2. As the owner, I want the cat to hold up a sign with the number of waiting agents, so that I know at a glance how many need me.
3. As the owner, I want the cat to bounce while agents are waiting, so that I notice it in my peripheral vision.
4. As the owner, I want both `blocked` and `waiting` agents counted, so that permission prompts and input requests are both caught.
5. As the owner, I want agents that are `working` or `done` ignored, so that the count means "needs me now".
6. As the owner, I want the count to update within a few seconds of an agent starting or stopping to wait, so that the signal is current.
7. As the owner, I want to left-click the cat and see the waiting agents listed by workspace and title, with whether each needs permission or input and a short reason, so that I can pick which one to handle.
7a. As the owner, I want each row to say what choosing it will do (switch to the terminal tab, open the worktree so I click the chat tab, or only bring Orca forward), so that I know before I click.
8. As the owner, I want the list to say "现在没有 agent 在等你 / No agents waiting" when nothing waits, so that a click never shows an empty menu.
9. As the owner, I want choosing a terminal agent to switch Orca to that agent's terminal tab, so that I land on the prompt.
10. As the owner, I want choosing a chat agent in a git worktree to open that worktree in Orca, so that I am one tab away from the chat.
11. As the owner, I want choosing an agent in a folder workspace to at least bring Orca to the front, so that the click still does something useful.
12. As the owner, I want Orca brought to the front after any choice, so that I don't have to find the window.
12a. As the owner, I want a short message near the cat when switching the terminal tab or opening the worktree fails, saying which step and why, gone after a few seconds, so that I don't mistake a failed command for a broken pet.
13. As the owner, I want the cat to look different (grey, "?") when Orca or the `orca` CLI can't be reached, so that I don't mistake "broken" for "nothing waiting".
13a. As a new owner, I want the grey cat's menu to say which failure it hit (no `orca` command and where it looked, Orca not running, an Orca error, a timeout, unreadable output) and one thing to do about it, and that it keeps retrying, so that I fix the right thing without restarting the pet.
14. As the owner, I want to drag the cat anywhere on screen, so that it doesn't cover what I'm working on.
15. As the owner, I want the cat to come back where I left it after a restart, so that I place it once.
16. As the owner, I want the cat to stay above other windows and on every Space, so that it is always visible.
17. As the owner, I want the cat to not take keyboard focus or show a Dock icon, so that it never interrupts typing.
18. As the owner, I want a launch-at-login toggle in the right-click menu, so that the pet starts with my Mac.
19. As the owner, I want to quit from the right-click menu, so that I can turn it off without Activity Monitor.
20. As the owner, I want to build and install the app with one script, so that I don't need Xcode project knowledge.
21. As the owner, I want a README in Chinese and English with a screenshot, so that I know how to install and use it.
22. As a contributor, I want the parsing and state logic tested against fixtures of real `orca` output, so that changes to Orca's JSON are caught by tests.
23. As the owner, I want to snooze the cat for 30 minutes or an hour from the right-click menu, so that it leaves me alone while I focus without my having to quit and relaunch it.
24. As the owner, I want a menu bar item with the time left and Resume while the cat is snoozed, so that I can bring it back early.

## Implementation Decisions

- **Stack**: native Swift + SwiftUI inside an AppKit borderless, non-activating floating panel. Built with Swift Package Manager; no Xcode project. Minimum macOS 13 (for `SMAppService`).
- **Package layout**: a library `OrcaPetCore` holds all logic that can be tested without a window. The executable `OrcaPet` is the thin shell: panel, cat drawing, menus, timer.
- **Command runner seam**: every call to the `orca` CLI goes through a `CommandRunner` protocol that takes an argument list and returns stdout bytes. The real adapter runs the `orca` binary as a subprocess; tests use a fake that returns recorded JSON and records the arguments it was given. The real adapter looks for `orca` on `PATH`, then in `/Applications/Orca.app/Contents/Resources/bin/orca` and `~/Applications/Orca.app/...`.
- **Orca client** (`OrcaClient`, in core): 
  - `waitingAgents()` runs `orca agent list --json`, decodes the envelope `{ ok, result: { agents: [...] } }`, keeps agents whose `state` is `blocked` or `waiting`, sorted oldest `updatedAt` first. Unknown fields are ignored; unknown states are treated as not waiting. `ok: false` or undecodable output is an error.
  - `show(agent)` asks Orca to show an agent, best effort, following `WaitingAgent.showAction` (`switchToTerminal`, `openWorktree`, `bringOrcaForward`):
    - Terminal agent (`kind` is not `chat`): run `orca terminal list --json`, find the terminal whose `tabId` and `leafId` match the agent's `paneKey` (`<tabId>:<leafId>`), then `orca terminal switch --terminal <handle> --json`.
    - Chat agent, or a terminal agent whose terminal can't be found, in a git worktree (`worktreeId` not starting with `folder:`): `orca worktree activate --worktree id:<worktreeId> --json`.
    - Folder workspace: no workspace command; the CLI cannot open folder workspaces yet.
    - In every case, finish with `orca window focus main --json` to bring Orca to the front. A failed step does not stop later steps.
    - Returns the first failed step as a `ShowFailure` (`switchToTerminal` or `openWorktree`) with a reason on one line, cut to 100 columns: Orca's error message (or, when the message is empty or just repeats the error code, the first of `error.data.nextSteps`), a bilingual text for local errors (CLI missing, timeout, exit status, unreadable output), "its terminal is gone" when no terminal matches the `paneKey`, or `出错了 / Something went wrong: <error>` for any other error. A failed `window focus` is not reported.
- **Menu rows** (`WaitingAgent.menuEntries(for:)`, in core): one row per waiting agent, in poll order. Title: state tag (`权限 / Permission` for `blocked`, `输入 / Input` for `waiting`) · repo / workspace · title. When several agents share repo, workspace and title, each gets ` #` plus the first 6 characters of its session ID, or the whole ID if those 6 also clash. Second line (`detail`): the hint, then ` · ` and the reason, 50 columns at most (East Asian wide and full-width characters and emoji count as 2 columns). Hint: what choosing the row does, from `showAction`: `→ 终端 / Terminal`, `→ worktree，再点聊天 / then chat` (chat agent), `→ worktree` (terminal agent without a pane), `→ 只开 Orca / Orca only`. Reason: the last assistant message with whitespace collapsed to one line, cut to the columns the hint leaves, ending in "…"; the full message stays in the tooltip.
- **Pet state** (`PetMood`, in core): `napping`, `alert(count)`, `offline`. Derived from the latest poll result: success with zero waiting → napping; success with n > 0 → alert(n); error → offline. The offline status line says the pet keeps retrying and needs no restart.
- **Offline reason** (`PetModel.offlineReason`, an `OfflineReason`, in core): set from the error of each failed poll and cleared by the next good one. `title` says what went wrong and `nextStep` (50 columns at most) what to do: `cliNotFound` → install Orca in Applications, with `searchedPaths` built from the `CLISearch` that `LocatingCommandRunner` tried: one row with how many distinct `PATH` directories it looked in (those that are already a fixed location aren't counted), then the fixed locations, each once, with the home directory written as `~`, at most 8 rows (the last becomes "…还有 N 个位置 / N more"). No `PATH` entry or home directory is shown, since the menu can end up in a screenshot. `cliUnlaunchable` (an `orca` was found but `Process.run()` failed: not a program, a broken script, the wrong architecture, gone since) → reinstall Orca; `LocatingCommandRunner` then forgets that `orca` and looks again on the next poll, and `locate` never picks a directory named `orca`. `cli` with code `runtime_unavailable` → open Orca; any other `cli` error → Orca's readable text (the same `nextSteps` fallback as the jump notice), else its code, else "请打开 Orca 再试 / Open Orca and try again"; `timedOut` → reopen Orca; `exitStatus` → open Orca first; `unreadableOutput` → update Orca or the pet. When the cat is offline the left-click menu shows the status line, then a two-line row with the title and next step, then a "查找过的位置 / Searched paths" submenu when there are searched paths.
- **Poller** (`PetModel`, in core, `@MainActor`, observable): refreshes every 3 seconds, never runs two refreshes at once, publishes the mood and the waiting list. It exposes `refresh()` so tests drive it without a timer.
- **Jump notice** (`PetModel.notice`): after `show(agent)`, a failure sets `notice` to two lines, the failed step (`没能切到终端标签 / Couldn't switch to its terminal tab` or `没能打开 worktree / Couldn't open its worktree`) then the reason. A one-shot timer armed through `PollScheduler` clears it after 4 s; choosing another agent clears it at once. Snoozing clears it too, and a jump that fails while the cat is snoozed sets none. Each `show` call is counted, and a result that arrives after a later `show` call has started is dropped: a slow Orca answer to an earlier click neither replaces the later notice nor arms a second timer. The poll and snooze end timers are untouched. The app shows it in a click-through, non-activating bubble panel above the cat (below it when the cat is at the top of the screen) that can never become the key or main window; while it shows, it follows the cat window's `NSWindow.didMoveNotification`, so it moves with the cat when the cat is dragged.
- **Animation rate** (`PetModel.frameInterval`, in core): the cat redraws 30 times a second while alerting and 4 times a second while napping or offline. While the panel's occlusion state says it is not visible (another Space, covered by a full-screen app, screen locked), `frameInterval` is nil and the animation pauses. The drawing is a function of the clock, so it resumes in place.
- **Poll rate** (`PetModel.pollInterval`): 3 s normally, 30 s while the screens sleep or the user session is inactive (locked, or another user has the console). The app reads the session state at launch from `CGSessionCopyCurrentDictionary()` (`PowerState(sessionInfo:)`), so a login item started on the lock screen polls slowly from the start, and then forwards the four `NSWorkspace` sleep/session notifications to `PetModel.handle(_:)`. Fast polling resumes only when both screens and session are back, and resuming polls at once. The timer is armed through a `PollScheduler` seam: a run-loop `Timer` in the app, a fake in tests.
- **Snooze** (`PetModel.snooze(for:)`, `resume()`): snoozing hides the panel, sets `frameInterval` to nil, cancels the poll timer and arms an end-of-snooze timer through the same `PollScheduler`, cancelled when the snooze ends; `refresh()` does nothing while snoozed. `stop()` cancels only the poll timer, so a snoozed cat always has its end timer. The snooze ends when that timer fires, from "恢复 / Resume", or on any sleep/session event that arrives after the end time (a run-loop timer can fire late after the Mac sleeps). Ending it re-arms polling at the current `pollInterval`, polls at once and shows the cat where it was; the app then re-reads the panel's occlusion state instead of waiting for a notification, so the animation restarts. While snoozed, an `NSStatusItem` (a `moon.zzz` symbol) is in the menu bar; its menu shows `PetModel.snoozeTimeLeftText` ("还剩 N 分钟 / N min left", whole minutes rounded up, refreshed each time the menu opens) and Resume. The snooze lives only in memory and does not survive a restart. `PetModel` takes a `now` clock so tests control time.
- **Status source**: only `orca agent list`. Bot "Needs you" items are out of scope.
- **Alerting**: only the pet itself. No system notifications, no sound.
- **Window**: borderless `NSPanel`, `nonactivatingPanel`, floating level, joins all Spaces, transparent background, no shadow. Default origin is the bottom-right of the main screen's visible frame with a margin. Position persists in `UserDefaults`.
- **Mouse**: a mouse-down that moves more than a few points is a drag; otherwise left-up opens the agent menu and right-up opens the settings menu.
- **Launch at login**: `SMAppService.mainApp` register/unregister, state shown as a checkmark. Works only when running as the packaged `.app`.
- **Packaging**: `scripts/build-app.sh` builds release, assembles `OrcaPet.app` with an `Info.plist` (`LSUIElement` = true, so no Dock icon), and ad-hoc signs it. Unsigned distribution; the owner builds locally.
- **Character**: an original chubby orange tabby drawn from SwiftUI shapes: round body, round head with two triangular ears, darker orange stripes on the forehead and back, cream muzzle and belly, small pink nose, a curled tail. It must not resemble any existing cartoon, mascot or brand cat (no lucky-cat raised paw, no famous-cat features). Awake, it holds a small white sign with the count in both paws.
- **Strings**: Simplified Chinese first, English second, in one string ("退出 / Quit").

## Testing Decisions

- Good tests exercise behaviour through `OrcaClient`, `PetModel` and `PetMood` with a fake `CommandRunner`; they do not test private helpers or SwiftUI drawing.
- Fixtures are recorded from real `orca agent list --json` and `orca terminal list --json` output on the owner's machine, then anonymised (IDs, paths, titles and messages replaced). They live beside the tests.
- Seams under test:
  1. `OrcaClient.waitingAgents()`: catches JSON shape changes and state filtering; misses subprocess problems.
  2. `OrcaClient.show(_:)`: asserts the exact `orca` argument lists issued per agent kind; misses whether Orca actually switched tabs (checked by hand).
  3. `PetModel.refresh()`: asserts mood and list transitions including errors, and the `offlineReason` for each kind of error and its clearing when Orca is back; misses timer, animation and how the menu lays out the reason (checked by hand).
  4. `PetModel.frameInterval`, and the timer `PetModel` arms through a fake `PollScheduler`: assert the redraw rate per mood and visibility, and the poll interval at launch and after each sleep/session event; miss whether AppKit delivers the occlusion and sleep notifications (checked by hand).
  4a. `ProcessCommandRunner` and `LocatingCommandRunner.run(_:)` with fake `orca` scripts: assert the `CLISearch` in `cliNotFound`, `cliUnlaunchable` for a missing file or a broken script, that a directory named `orca` is skipped and that an `orca` that stops starting is looked for again; miss which paths a Finder-launched app really has on `PATH`.
  5. `PowerState(sessionInfo:)`: reads the lock and on-console flags from dictionaries shaped like `CGSessionCopyCurrentDictionary()`; misses whether macOS still uses those keys.
  6. `PetModel.snooze(for:)` and `resume()`, with a fake `PollScheduler` and a fake clock: assert no redraw, no poll timer and no polls while snoozed, the end by timer, by Resume and by a late wake, and the time-left text; miss whether the panel hides and the menu bar item appears (checked by hand).
  7. `WaitingAgent.menuEntries(for:)`: asserts row titles, click hints, twin disambiguation and reason truncation; misses how NSMenu lays out the two-line rows (checked by hand).
  8. `OrcaClient.show(_:)` result and `PetModel.notice`: assert which failure is reported with which reason, that Orca still comes forward, that the notice clears on the notice timer and polling goes on, and that a snooze clears it, blocks a new one and keeps its own end timer, and that a late result from an earlier click neither replaces the later notice nor leaves an extra timer; miss how the bubble looks, that it follows a dragged cat and that it never takes focus (checked by hand).
- The window shell, drawing and the real subprocess adapter are checked by running the app.
- CI runs `swift build` and `swift test` on a GitHub macOS runner.

## Out of Scope

- Answering or approving prompts.
- Bot "Needs you" items.
- Agents on remote Orca hosts or environments.
- Notifications, sound, multiple pets, themes.
- Signed or notarised releases, Homebrew.
- Focusing a specific chat tab (no CLI command exists yet).

## Further Notes

- Polling one `orca agent list` takes about 0.3 s on the owner's machine, so a 3 s interval is cheap. Orca's plugin events (`agent.status.changed`) are only available inside Orca plugins, so the pet polls.
- If Orca later adds a command to focus a chat tab or open a folder workspace, `OrcaClient.show(_:)` is the one place to change.
