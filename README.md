# Project Manage

A desktop app for reading, viewing, and editing Microsoft Project XML schedules — with Claude Code sitting right inside the window, wired straight into your currently open project.

Think of it as **MS Project + an AI co-pilot that already knows which file you're working on**.

## Why this exists

Planning tools like Microsoft Project are great for structured schedules but bad for the day-to-day grind: "shift this member's tasks a day because they're off Friday afternoon", "who's free next Tuesday", "regenerate the biweekly status report". Those are conversations, not form fills.

This app puts the schedule on the left, a real terminal on the right, and lets `claude` (or any CLI you run) operate on the currently open XML file through a built-in MCP server. No context switching, no copy-pasting file paths, no restarting sessions when you switch projects.

## What you can do

- **Open any Microsoft Project XML file** and see it as a Gantt chart, Team Planner, task list, or resource list.
- **Filter and navigate** a two-week rolling window; Today button snaps back to the current week.
- **Export** the current view to a clean HTML page (Gantt, Team Planner, or Task List per member) and share it as-is.
- **Edit the schedule from Claude** — adding days off, moving tasks, rebalancing workload, creating milestones — using natural language. The MCP server writes changes back to the XML and the app hot-reloads the view.
- **Run any command** in the embedded terminal: `git`, `python scripts/…`, `claude`, whatever fits your flow. The terminal spawns in the project's folder automatically when you open a file.
- **Type Vietnamese** via the separate input bar below the terminal (IME-friendly), or type directly in the terminal for English and keyboard shortcuts.
- **Work offline.** Hive caches everything; the XML file is the source of truth.
- **Light / dark / system theme**, remembered across launches.

## How the app and Claude stay in sync

1. You open a project in the app.
2. The app writes its path to `~/.config/project_manage/current_project.txt`.
3. The MCP server reads that file on every tool call — it always knows what "the project" means.
4. Switching projects in the UI needs no terminal restart: Claude's next tool call picks up the new file automatically.

The upshot: you never have to tell Claude which XML to edit. You just open it in the app and ask.

## Install (for users)

You do **not** need Flutter, Dart, or any dev toolchain. A maintainer builds the app once and hands you a ready-to-run bundle — just download, install, and launch.

### 1. Install the Claude Code CLI

The terminal panel runs `claude` inside the app, so install it first:

```bash
npm install -g @anthropic-ai/claude-code
claude --version   # confirm it's on PATH
```

(If you don't have Node.js: install it from [nodejs.org](https://nodejs.org) first — LTS version.)

### 2. Get the bundle

Ask the maintainer for the latest release, or grab it from the project's Releases page. You should receive:

- **Windows:** `ProjectManage-win-x64.zip`
- **macOS:** `ProjectManage-macos.zip` (or `.dmg`)

Both include the app, the MCP server binary, and an install script.

### 3a. Install on Windows

1. Unzip the bundle into `C:\Program Files\ProjectManage\` (or any folder you own).
2. Double-click `install.bat` (shipped in the bundle). It writes a `.mcp.json` at `%USERPROFILE%\.claude\` pointing at the bundled MCP server — so Claude finds it automatically.
3. Launch `project_manage.exe`. If SmartScreen warns about an unsigned app, click *More info → Run anyway*.
4. The first time you open a project, run `/login` in the terminal panel to authenticate Claude.

### 3b. Install on macOS

1. Unzip the bundle.
2. Drag `project_manage.app` into `/Applications`.
3. Open Terminal and run the bundled installer:
   ```bash
   bash install.sh
   ```
   It copies the MCP binary to `/usr/local/bin/project-manage-mcp` and writes `~/.claude/.mcp.json`.
4. First launch: Gatekeeper will block the unsigned app. Right-click `project_manage.app` → *Open* → confirm. (Or from Terminal: `xattr -d com.apple.quarantine /Applications/project_manage.app`.)
5. Run `/login` in the terminal panel to authenticate Claude.

### Troubleshooting

- **"claude: command not found"** inside the terminal panel → the CLI isn't on PATH. Reopen your shell after `npm install -g …`, or install Node.js first.
- **SmartScreen / Gatekeeper won't let me open it** → the app isn't code-signed yet (see *Build and publish*). Use the right-click *Open* trick once — after that, it launches normally.
- **Claude doesn't know about the project** → check that `.mcp.json` landed in `~/.claude/` (or the project folder) with a correct absolute path to the MCP binary. Run `claude mcp list` to verify.

---

## Build and publish (for maintainers)

You only need this if you're building distributables to hand to other people. End-users don't.

### Requirements
- Flutter SDK 3.10.4+
- Dart SDK 3.10.4+
- Xcode (for macOS builds) / Visual Studio Build Tools (for Windows builds)

### Build a release bundle

**Windows (run on Windows):**
```powershell
cd app
flutter build windows --release
# Output: app\build\windows\x64\runner\Release\

cd ..\mcp_server
dart compile exe bin\mcp_server.dart -o bin\mcp_server.exe
```

**macOS (run on macOS):**
```bash
cd app
flutter build macos --release
# Output: app/build/macos/Build/Products/Release/project_manage.app

cd ../mcp_server
dart compile exe bin/mcp_server.dart -o bin/mcp_server
```

The MCP server binary is **platform-specific** — build it on the same OS you're shipping to.

### Package the bundle

Lay out a folder like this, zip it, and hand it over:

```
ProjectManage-win-x64/          (or ProjectManage-macos/)
├── project_manage.exe          (Windows) or project_manage.app (macOS)
├── <all Flutter runtime DLLs / Frameworks>
├── mcp_server.exe              (Windows) or mcp_server
└── install.bat                 (Windows) or install.sh (macOS)
```

Example `install.bat`:
```bat
@echo off
mkdir "%USERPROFILE%\.claude" 2>nul
(
  echo {
  echo   "mcpServers": {
  echo     "project-manage": {
  echo       "command": "%~dp0mcp_server.exe",
  echo       "args": []
  echo     }
  echo   }
  echo }
) > "%USERPROFILE%\.claude\.mcp.json"
echo Installed. Launch project_manage.exe.
```

Example `install.sh`:
```bash
#!/bin/bash
set -e
BIN="$(cd "$(dirname "$0")" && pwd)/mcp_server"
sudo install "$BIN" /usr/local/bin/project-manage-mcp
mkdir -p "$HOME/.claude"
cat > "$HOME/.claude/.mcp.json" <<EOF
{
  "mcpServers": {
    "project-manage": {
      "command": "/usr/local/bin/project-manage-mcp",
      "args": []
    }
  }
}
EOF
echo "Installed. Launch project_manage.app."
```

### Sign and notarize (optional but recommended)

Unsigned apps trigger SmartScreen / Gatekeeper warnings on first launch. For smoother onboarding:
- **Windows:** sign the `.exe` with SignTool using an Authenticode certificate.
- **macOS:** `codesign` the `.app` with a Developer ID certificate, then run `xcrun notarytool submit` to notarize.

Alternative packaging options:
- [`msix`](https://pub.dev/packages/msix) pub package — makes a Windows `.msix` installer in one command.
- [`create-dmg`](https://github.com/create-dmg/create-dmg) — wraps a macOS `.app` into a drag-to-Applications `.dmg`.
- [`flutter_distributor`](https://github.com/leanflutter/flutter_distributor) — automates build + pack for multiple platforms.

---

## Build from source (for app development)

If you're hacking on the app itself:

```bash
# App (hot-reload dev mode)
cd app
flutter pub get
flutter run -d windows     # or macos / linux

# MCP server
cd mcp_server
dart pub get
dart compile exe bin/mcp_server.dart -o bin/mcp_server_v3.exe
```

`.mcp.json` at the repo root points Claude Code at `mcp_server_v3.exe` for local development.

## MCP tools exposed to Claude

| Tool | Use it for |
|------|------------|
| `read_project` | Full dump — tasks, resources, metadata |
| `list_tasks` | Filter by date, person, status, milestones, critical path, name |
| `list_resources` | Who's on the team |
| `get_task` / `update_task` / `add_task` / `delete_task` | Task CRUD |
| `assign_task` | Put a person on a task |
| `bulk_update_tasks` | Move many tasks in one call |
| `get_project_summary` | Completion, counts, date range |
| `get_resource_workload` | Daily load per person, with gaps highlighted |
| `list_days_off` / `add_days_off` / `remove_days_off` | Holidays and personal leave |

Every tool has an optional `filePath`. Leave it out and it uses the project currently open in the app.

## Example things to ask Claude

- *"List the tasks assigned to the designer next week."*
- *"One of the devs is off Friday afternoon — push their tasks without breaking the downstream."*
- *"Who's underloaded the week of April 20?"*
- *"Generate a biweekly status report comparing progress to two weeks ago."*
- *"Add a 20% buffer after each milestone and update the end date."*

## Status

Working today: opening XML, Gantt / Team Planner / Tasks / Resources views, HTML export, embedded terminal, MCP editing, offline cache, theme toggle.

On the roadmap:
- In-app task editing (today you edit via Claude or the raw XML)
- Microsoft Project `.mpp` binary format support

## Tech stack

| Layer | Choice |
|-------|--------|
| App framework | Flutter (desktop: Windows / macOS / Linux) |
| Language | Dart |
| State | Provider |
| Local cache | Hive |
| XML parsing | `xml` package |
| Embedded terminal | `xterm` + `flutter_pty` |
| AI bridge | MCP (JSON-RPC 2.0 over stdio, `2024-11-05`) |

## Repository layout

```
app/            Flutter desktop app
mcp_server/     Standalone Dart MCP stdio server
docs/           Per-project notes, reports, resource mappings
scripts/        Small Python helpers for XML edits
projects/       Your actual .xml files (gitignored)
.mcp.json       Points Claude Code at the compiled MCP server
```

## License

TBD
