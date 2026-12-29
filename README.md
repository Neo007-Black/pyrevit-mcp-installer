# pyRevit MCP: All-in-One Installer

*by Tay Zar*

Connect **Claude, Codex, ChatGPT Desktop, or Antigravity** to **Autodesk Revit** with one Windows setup file. It installs pyRevit and sets up the selected local MCP connections.

> **Tip:** work on a copy of your model first.

> **Unofficial project.** Not made or endorsed by pyRevit Labs, Autodesk or Anthropic.

![Installer window](docs/images/install.png)

## Features

- Pick the **Revit versions** to set up (2019 and newer).
- Two connection methods: **Agent MCP** (built into pyRevit 7.1) and **Routes** (MCP extension).
- Connects **Claude Desktop**, **Claude Code**, **Codex**, **ChatGPT Desktop**, and **Antigravity Desktop, CLI, and IDE**. Select only the clients you use.
- **Offline install** of pyRevit, Python and Python packages. No `uv` or `pip` needed.
- **Preview** shows every change before anything happens.
- **Uninstall** removes recorded MCP settings and keeps the CLI applications. A separate, opt-in mode removes setups made another way.
- Routes requests require a **secret key**.

## Quick start

1. Download `PyRevitMCP-Setup.exe` from the **Releases** page.
2. Save your work, close all Revit windows and **quit the selected AI clients**.
3. Run the EXE, tick your Revit versions and clients, click **Preview**, then **Install**.
4. Open Revit with a project, then open your AI client.
5. Ask: *"List the levels in my Revit model. Read only."*

Full instructions with pictures: **[Step-by-step tutorial](docs/TUTORIAL.md)**

Starting with v1.2.3, tick **Claude Code**, **Codex CLI** or **Antigravity CLI** to install a missing command and connect it to MCP in one run. Options marked **install online** use WinGet (Windows App Installer) for the current user. Preview lists the packages. Confirmation accepts their package and source agreements. Sign in to each new CLI from a new terminal. Uninstall removes the recorded MCP connections and keeps the CLIs.

## Requirements

| Item | Needed |
|---|---|
| Windows | Windows 10 or 11, 64-bit |
| Revit | 2019 or newer, already installed |
| AI client | Claude Desktop, Claude Code, Codex, ChatGPT Desktop, or Antigravity. ChatGPT Desktop setup uses the Codex CLI |
| Internet | Required for missing CLI downloads and most AI sessions. Existing clients can be configured offline. |
| Admin rights | The installer does not ask for them |

## Which method?

| | Agent MCP | Routes |
|---|---|---|
| Revit | 2021 and newer | 2019 and newer (the only choice for 2019–2020) |
| pyRevit | 7.1 | 6.5.5 for 2019–2020, 7.1 for newer |
| Connection | Local named pipe | `localhost:48884` with a secret key |
| Approving changes | pyRevit asks Keep or Discard | AI client's permission prompts only |
| Several Revit sessions | Choose the session in your AI client | Choose the session in your AI client (v1.1.0 and later) |
| Server name | `pyrevit` | `pyrevit-routes` |

ChatGPT uses a **local desktop plugin**. It works in local ChatGPT Desktop chats on this PC; it does not connect ChatGPT web or mobile. The installer adds a local plugin marketplace through the Codex CLI. Codex can also receive direct MCP entries. The plugin may also appear in Codex because both apps share local plugins. See the [tutorial](docs/TUTORIAL.md) for checks.

The Codex and ChatGPT Desktop options are available in v1.2.0 and later. Antigravity Desktop, CLI, and IDE support is available in v1.2.1 and later.

## Test status

Results reported by the author, Tay Zar, as of 2026-11-26.

| Area | Status |
|---|---|
| Routes on Revit 2019 | Verified |
| Routes on Revit 2024 | Verified |
| Claude Desktop and Claude Code | Verified |
| Agent MCP set up by this installer | Verified |
| Revit 2020, 2023, 2025-2027 | Verified |
| Tools that change the model | Verified |
| Offline pyRevit and MCP payload | Verified |
| Uninstall | Verified |

## Documentation

- [Tutorial: install, use, uninstall, troubleshoot](docs/TUTORIAL.md)
- [Build the EXE from source](docs/BUILD.md)
- [Security notes](SECURITY.md)
- [Third-party software and licenses](THIRD-PARTY-NOTICES.md)

## Credits

- [pyRevit](https://github.com/pyrevitlabs/pyRevit) by pyRevit Labs and contributors
- [mcp-server-for-revit-python](https://github.com/mcp-servers-for-revit/mcp-server-for-revit-python) by Juan Rodriguez and contributors (MIT), included here with changes

## License

The installer is released under the MIT License (see the `LICENSE` file). Bundled third-party software keeps its own licenses; see [Third-party software and licenses](THIRD-PARTY-NOTICES.md).
