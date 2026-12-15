# orca-pet

macOS desktop pet (Swift/SwiftUI, SwiftPM) that shows which Orca agents are waiting for the owner.

- Build: `swift build`. Test: `swift test`. Package the app: `scripts/build-app.sh`.
- Logic lives in the `OrcaPetCore` library and is tested with fixtures in `Tests/OrcaPetCoreTests/Fixtures`. The `OrcaPet` executable is the thin AppKit/SwiftUI shell.
- The app is read-only toward Orca: it reads agent status and asks Orca to show a tab. It never answers or approves prompts.
- User-facing text: Simplified Chinese first, English second.
- Fixtures must be anonymised: no real session IDs, paths, usernames or messages.

## Agent skills

### Issue tracker

Issues live in GitHub Issues on Torres7707/orca-pet, via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default five-role vocabulary (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.
