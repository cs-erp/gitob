# gitob Roadmap

`gitob` is a lightweight Windows tray application (Lazarus / Free Pascal) that watches a
user-defined list of local Git repositories and warns when work is left **uncommitted** or
**unpushed**. Commit/push/pull operations are delegated to **TortoiseGit**
(`TortoiseGitProc.exe`), which must be installed on the system.

---

## Design Overview

| Concern | Decision |
|---|---|
| Language / IDE | Free Pascal 3.3.1 + Lazarus 4.99 (LCL), Win64, `{$mode objfpc}{$H+}` |
| Tray | LCL `TTrayIcon` (`ExtCtrls`) + `TPopupMenu` |
| Repo state | `git` CLI: `git -C <path> status --porcelain=v2 --branch` |
| Git binary | TortoiseGit's bundled `git.exe` (if present), then `git.exe` on `PATH`, then common Git install paths |
| TortoiseGit | `TortoiseGitProc.exe` located via registry `HKLM/HKCU\SOFTWARE\TortoiseGit\ProcPath`, default install dirs, then `PATH` |
| Config | INI file in `%APPDATA%\gitob\gitob.ini` |
| Icons | Drawn at runtime (no binary assets required): clean / dirty / unpushed / error |
| Forms | Lazarus design-time forms (`src/uMain.lfm`, `src/uSettings.lfm`); dynamic menus and icons are populated in code |
| Dependencies | LCL only (no external packages required to build) |
| Tests | Console test programs + fixture repos under `temp/` (never inside source dirs) |

### Tray state rules (confirmed with user)

- **Green check** — all watched repos are clean and pushed.
- **Amber `!`** — at least one repo has only uncommitted changes (staged, unstaged,
  untracked or conflicts), with no unpushed commits.
- **Red `!`** — at least one repo has unpushed commits or a committed branch with no
  upstream.
- **Gray `?`** — no repo is dirty/unpushed, but at least one repo is in an error state
  (path missing, not a Git repo, `git` failed).
- Priority when multiple repos are watched: red > amber > gray > green.
- Tooltip and manager window show the exact per-repo reason (e.g. `2 changes: 1 staged,
  1 untracked`, `2 unpushed`, `No upstream`).

### TortoiseGit commands used

`TortoiseGitProc.exe /command:<cmd> /path:"<repo>"`

Supported commands: `commit`, `push`, `pull`, `sync`, `log`, `repostatus`, `revert`.
TortoiseGit dialogs run asynchronously, so `gitob` re-checks the repo shortly after
launching a command and on the next poll.

---

## Phases

### Phase 0 — Documentation & Scaffolding
- [x] `ROADMAP.md` (this file)
- [x] Update `README.md` (overview, requirements, build, usage, status legend)
- [x] Lazarus project skeleton (`gitob.lpi`, `gitob.lpr`, `src/` units)
- [x] Confirm open design questions with the user

### Phase 1 — Core Model, Config & Git Status
- [x] `RepoStatus` model: path, name, branch, status flags, counts, error message
- [x] Config store: load/save repo list, poll interval, notifications, autostart,
      ignore-untracked option
- [x] Git runner: execute git with timeout and capture output (`TProcess`)
- [x] Status parser for `git status --porcelain=v2 --branch`:
  - branch, upstream, ahead/behind counts
  - staged / unstaged / untracked / conflicted counts
  - no-upstream, detached HEAD, initial repo, not-a-repo, missing path/git errors
- [x] Unit + integration tests for parser, config and real fixture repos under `temp/`
      (42 tests passing)

### Phase 2 — Tray Shell & Icons
- [x] Main form as hidden tray host; close button hides to tray
- [x] Runtime-drawn icons: green check, amber `!`, red `!`, gray `?`
- [x] Dynamic popup menu: per-repo status + TortoiseGit actions, global actions
- [x] Tray hint with multi-repo summary; double-click opens manager window
- [x] Single-instance guard (named mutex)

### Phase 3 — Monitoring Engine
- [x] Polling timer (default 15 s, configurable 5–300 s)
- [x] Detect transitions into dirty/unpushed and show balloon notification
      (optional, on by default; suppressed until repo becomes clean again or changes state)
- [x] Manual "Refresh now", automatic refresh after launching a TortoiseGit command
- [x] Pause/resume watching ("Pause watching" menu item)

### Phase 4 — TortoiseGit Integration
- [x] Locate `TortoiseGitProc.exe` (registry → default paths → PATH)
- [x] Locate `git.exe` (TortoiseGit dir → PATH → common Git install dirs)
- [x] Missing TortoiseGit: warn once at startup, keep watching, disable commit/push
      actions
- [x] Launch commands via `ShellExecuteW` with proper quoting (spaces/unicode paths)
- [x] Menu entries: Commit…, Push…, Pull…, Sync…, Log…, Revert…, Repo status

### Phase 5 — Repo Management & Settings UI
- [x] Manager window: list of repos with icon, branch, status, path and last checked
- [x] Right-click context menu on a repo row with the same actions as the tray submenu
- [x] Add repository via folder picker; validate it is a Git work tree (`.git` present)
- [x] Remove repository (with confirmation), open in Explorer, double-click row
- [x] Settings dialog: poll interval, balloon notifications, start with Windows
      (HKCU `Run`), ignore untracked files option (on by default)
- [x] `--show` command-line flag to open manager window at startup (useful for testing
      and shortcuts)

### Phase 6 — Polish, Testing & Release
- [x] Error handling for missing/broken repos and missing `git.exe` (never crashes)
- [x] Test programs in `temp/`:
  - `test_core.lpr`: parser, config, real git fixture integration (42 checks)
  - `test_system.lpr`: TortoiseGit/git discovery, autostart query
  - fixture repos: clean, dirty, empty, no-upstream, broken
  - visual verification screenshot of manager window and red `!` tray icon
- [x] Final README/usage docs update
- [ ] Application version info resource / manifest
- [ ] Optional: portable mode (INI next to exe) and release zip script
- [ ] Optional: activate existing manager window when a second instance is launched

---

## Ideas / Possible Later Enhancements

- **Auto-refresh on filesystem changes** (`ReadDirectoryChangesW` / shell notify) instead
  of fixed polling, to reduce CPU and git process spawns.
- **Balloon click action**: click balloon to open TortoiseGit Commit/Push for that repo.
- **Per-repo overrides**: ignore specific repos during working hours, custom poll
  interval, per-repo ignore-untracked.
- **Tray icon count badge**: show number of offending repos.
- **Tray menu details**: show ahead/behind numbers directly in repo submenu.
- **Stash awareness**: report stashes or let user stash from menu (TortoiseGit `stashsave`).
- **Clone/init helper**: when adding a non-repo folder, offer to initialize or clone via
  TortoiseGit.
- **Nested repo discovery**: scan a parent folder for Git repos.
- **Localization**: English + Persian (RTL) UI strings.
- **CLI companion**: `gitob --status` prints state for scripts.

---

## Resolved Design Decisions

1. **Icon states**: amber `!` for uncommitted-only, red `!` for unpushed (or both),
   green check when clean, gray `?` for errors.
2. **UI scope**: tray menu + manager window (repo list, add/remove, settings dialog).
3. **Missing TortoiseGit**: warn and keep watching with commit/push disabled.
4. **Git binary**: TortoiseGit's bundled git first (if present), then `PATH`.
5. **Defaults**: poll every 15 s, balloon notifications on, start with Windows off by
   default, ignore untracked on by default (untracked build artifacts such as in
   `minilib` should not turn the icon amber).
