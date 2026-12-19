# gitob

Desktop tray watcher for local Git repositories, built with **Lazarus / Free Pascal**.

Add the local repos you care about and `gitob` sits in the Windows system tray:

- **White** — all repos are clean and pushed.
- **Red** — a repo has uncommitted changes (staged / unstaged / untracked /
  conflicts).
- **Green** — a repo has unpushed commits (or a committed branch with no upstream).
- **Blue** — a repo cannot be read (missing path, broken repo, git error).

Commit, push, pull, log, revert and status dialogs are opened in **TortoiseGit**
(`TortoiseGitProc.exe`), which must be installed on the system.

## Features

- Watch any number of local Git repositories (add/remove from the manager window or
  tray menu).
- Per-repo status via `git status --porcelain=v2 --branch`: branch, upstream,
  ahead/behind, staged/unstaged/untracked/conflicted counts, detached HEAD, initial
  repo, missing upstream.
- Tray icon with multi-line tooltip summary and balloon notification when a repo
  becomes dirty or unpushed (optional).
- **Push all** in the tray menu pushes every watched repo with the bundled/installed
  `git.exe` (`git -C <repo> push`), no TortoiseGit dialog, and reports which repos
  pushed, failed or were skipped.
- Per-repo tray submenu:
  - **Commit…**, **Push…**, **Pull…**, **Sync…**, **Log…**, **Revert…**, **Repo status…**
    (TortoiseGit)
  - **Open folder**, **Remove from watch**
- Manager window (double-click tray icon or `--show`):
  - repo list with state icon, branch, status text and path
  - **Add repository…**, **Remove**, **Refresh now**, **Commit…**, **Push…**,
    **Open folder**, **Settings…**
  - right-click a row for the same repo actions as the tray submenu (Commit, Push,
    Pull, Sync, Log, Revert, Repo status, Open folder, Remove)
  - closing the window hides it to the tray
- Settings: poll interval (5–300 s, default 15 s), balloon notifications, start with
  Windows (HKCU `Run`), ignore untracked files (on by default, so untracked build
  artifacts do not turn the tray icon amber).
- Pause watching from the tray menu; single-instance guard.

## Requirements

- Windows (Win64)
- [TortoiseGit](https://tortoisegit.org/) installed (`TortoiseGitProc.exe`)
- `git.exe` available (bundled with TortoiseGit if present, otherwise on `PATH` or in a
  standard Git install directory)
- To build: Lazarus 4.x / FPC 3.3.x (tested with Lazarus 4.99 / FPC 3.3.1)

## Build

```powershell
lazbuild gitob.lpi
```

The executable is produced as `gitob.exe` in the project root. Build artifacts
(`units/`, `*.ppu`, `*.o`, `*.lps`, `backup/`) are ignored by Git.

## Usage

1. Run `gitob.exe`; it starts hidden in the system tray.
2. Double-click the tray icon (or run `gitob.exe --show`) to open the manager window.
3. Click **Add repository…** and choose a local Git working tree.
4. `gitob` polls the repos every 15 seconds (configurable):
   - Green icon: all repos are clean and pushed.
   - Amber `!`: at least one repo has uncommitted changes only.
   - Red `!`: at least one repo has unpushed commits / no upstream.
5. Right-click the tray icon and open a repo's submenu, or select a row in the manager
   and click **Commit…** / **Push…** to launch TortoiseGit for that repository.
6. Use **Settings…** to change polling interval, notifications, autostart or untracked
   file handling. Balloon notifications are **off by default**; tick
   **Do not show balloon notifications…** to keep them off, or clear it to be notified
   when a repo needs attention. **Ignore untracked files** is enabled by default; turn
   it off if you also want untracked files to trigger the amber warning.

## Status Legend

| Tray icon | Meaning                                                       |
| -----------| ---------------------------------------------------------------|
| White     | All repos clean and pushed                                    |
| Red       | Uncommitted changes only                                      |
| Green     | Unpushed commits (or committed branch without upstream)       |
| Blue      | Error reading a repo (missing path / not a repo / git failed) |

When any watched repository has unpushed commits, the tray icon also shows a green
dot in its bottom-right corner (dirty/error colours keep their own tint, the dot
marks the unpushed part).

Per-repo status text examples:

- `Clean`, `Clean (2 behind)`
- `1 change: 1 untracked`, `2 changes: 1 staged, 1 unstaged`
- `2 unpushed`, `2 unpushed + 1 unstaged`
- `No upstream`, `No upstream + 1 unstaged`
- `Path not found`, `Not a Git repository`, `git.exe not found`

## Configuration

Stored in `%APPDATA%\gitob\gitob.ini`:

```ini
[General]
PollInterval=15
Notifications=0
AutoStart=0
IgnoreUntracked=1
RepoCount=2
[Repo0]
Path=D:\projects\my-repo
[Repo1]
Path=D:\projects\other-repo
```

## Testing

Test programs and fixture repositories live in `temp/` (never inside `src/`):

```powershell
fpc -Mobjfpc -Sh -Fusrc -FEtemp -FUtemp\units temp\test_core.lpr
.\temp\test_core.exe

fpc -Mobjfpc -Sh -Fusrc -FEtemp -FUtemp\units temp\test_system.lpr
.\temp\test_system.exe
```

`test_core` covers the porcelain v2 parser, config round-trip and real Git fixtures
(clean, staged/unstaged/untracked, unpushed, no upstream, empty repo, broken repo,
missing path, missing git). `test_system` checks TortoiseGit/git discovery and the
autostart registry query.

## Project Layout

```
gitob.lpi / gitob.lpr   Lazarus project files
src/uMain.pas / .lfm    manager/tray form (editable in Lazarus designer)
src/uSettings.pas / .lfm settings dialog (editable in Lazarus designer)
src/uGitStatus.pas      git runner, porcelain v2 parser, status helpers
src/uConfig.pas         INI config and repo list persistence
src/uSystem.pas         TortoiseGit/git discovery, ShellExecute launch, autostart
src/uIcons.pas          runtime-drawn tray/state icons
temp/                   Test programs, fixtures and screenshots
ROADMAP.md              Phased implementation plan, decisions and ideas
```

## Roadmap

See [ROADMAP.md](ROADMAP.md) for completed phases, resolved decisions and future ideas.

## License

MIT — see [LICENSE](LICENSE).
