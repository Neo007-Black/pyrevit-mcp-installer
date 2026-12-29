# v1.2.3

- Select Claude Code, Codex CLI or Antigravity CLI to install missing clients with WinGet and register the selected pyRevit MCP servers in the same run.
- Missing CLIs start unchecked. Preview shows the package IDs. Install uses the current Windows account and accepts the listed package and source agreements after confirmation.
- ChatGPT Desktop can install its Codex CLI dependency. Antigravity CLI can be selected separately from Desktop and IDE.
- Missing clients require internet access and WinGet (App Installer). Existing clients can be configured offline. Open a new terminal to sign in after installation.
- Uninstall keeps the CLI applications and removes the recorded MCP connections.

# v1.2.2

## Security & privacy
- Disabled proxy env inheritance (`trust_env=False`) on local Routes HTTP calls in `main.py` and redacted `?key=...` / `&key=...` from exception messages returned to AI clients.
- Switched Routes key comparison to constant-time comparison and made key file creation atomic/race-safe in `revit_mcp/security.py`.
- Removed `payload/python/Scripts/*.exe` shims containing local build paths and excluded test modules/preview assets from the packaged EXE (`Build-Payload.ps1`, `Build-Exe.ps1`).
- Masked `Claude-Data\claude_*` profile IDs in documentation screenshot mode (`Installer.ps1`).

## Fixed
- Synced `tools/sessions.py` port deduplication fix (`sorted(set(...))`) into the bundled payload.
- Preserved manually configured Claude Desktop entries (`-KeepExisting`), detected `Claude-Data` / `--user-data-dir` running Desktop instances, and deduplicated recorded client state entries.
- Merged incremental server entries in ChatGPT Desktop `mcp.json`, tracked `chatgptFolder` for partial-failure recovery/cleanup, and added Codex & ChatGPT Desktop discovery/removal to "Remove existing setup".
- Hardened `Get-PyRevitVersion` (3- and 4-part versions via `Invoke-Tool`), `Invoke-Tool` quoting, upfront portable-Python in-use check during install, `Restore-PyRevitSettings`, and uninstall config restoration.
- Fixed `UnboundLocalError` on malformed JSON in `document.py`, transaction rollback/doc cleanup/temp PNG cleanup in `family_builder.py`, `finally` stdout restore in `code_execution.py`, `winreg` handle leaks in `launch_tools.py`, and cached `WinDLL` handles in `sessions.py`.
- Hardened `exe/Launcher.cs` (resource disposal, `Alt+F4` guard while unpacking, null/directory checks), `Installer.ps1` (icon/sound/stream disposal, splash double-click guard), `New-Icon.ps1`, and `New-StartupSound.ps1`.
- Generalized stale "Claude"-only messages in the installer and docs, increased Install window log height, and refreshed all 4 screenshots in `docs/images/`.

# v1.2.1

- Added installer support for **Antigravity Desktop, CLI, and IDE**. Desktop and CLI share `~/.gemini/config/mcp_config.json`. The installer also supports the existing IDE-specific location when detected.
- Antigravity is auto-selected when detected on the PC.
- Both clean uninstall and "Remove existing setup" now support Antigravity MCP entries.

# v1.2.0

- Added installer choices for Codex MCP entries and a local ChatGPT Desktop plugin.
- The clean uninstaller removes only Codex entries and plugin components recorded by this installer.
- ChatGPT web and mobile are outside the local plugin connection.

# v1.1.0

## New

- **Routes works with several open Revit sessions.** Ask Claude to list them and pick one. If several are open and none is picked, nothing is sent.
- Running the installer again updates an MCP extension that it added earlier.

## Fixed

- Revit 2019 now appears in the list of installed Revit versions.

## Checked on the author's PC

- Routes: switching between Revit 2019 and Revit 2025, read only
- Agent MCP on Revit 2025: query, view image, dry run and an approved change

**Download:** `PyRevitMCP-Setup.exe` below.

**Install and update guide:** https://github.com/Neo007-Black/pyrevit-mcp-installer/blob/main/docs/TUTORIAL.md

The EXE is not code-signed, so Windows may show a SmartScreen warning. Check the file first.

SHA-256 of `PyRevitMCP-Setup.exe`:

```text
079CA2690EFBC941586DAF48455D8E1DB7889F0950B7E0005BD82866880CC695
```

Unofficial project, not made or endorsed by pyRevit Labs, Autodesk or Anthropic. Third-party software and licenses: https://github.com/Neo007-Black/pyrevit-mcp-installer/blob/main/THIRD-PARTY-NOTICES.md
