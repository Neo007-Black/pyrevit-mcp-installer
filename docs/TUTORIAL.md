# Step-by-step tutorial

- [Before you start](#before-you-start)
- [If you already have pyRevit](#if-you-already-have-pyrevit)
- [Step 1: Download and check the file](#step-1-download-and-check-the-file)
- [Step 2: Close Revit and AI clients](#step-2-close-revit-and-ai-clients)
- [Step 3: Start the installer](#step-3-start-the-installer)
- [Step 4: Choose your setup](#step-4-choose-your-setup)
- [Step 5: Preview and install](#step-5-preview-and-install)
- [Step 6: Start Revit, then your AI client](#step-6-start-revit-then-your-ai-client)
- [Step 7: Check the connection](#step-7-check-the-connection)
- [Step 8: First prompts](#step-8-first-prompts)
- [Uninstall](#uninstall)
- [Troubleshooting](#troubleshooting)

## Before you start

You need Windows 10 or 11 (64-bit), Revit 2019 or newer and a supported desktop app. Open the app once before setup.

Work on a **copy** of your model while you are learning.

## If you already have pyRevit

To add only ChatGPT Desktop, select the Revit years you use, keep **Agent MCP** for Revit 2021 or newer, and tick only **ChatGPT / Codex Desktop** under AI clients. Click **Preview**. If pyRevit 7 is already attached and Agent is configured, only the missing shared desktop entry is added. If Preview lists an upgrade or a switch, review the affected year and folder before installing.

You can usually keep it. The installer checks which pyRevit each Revit version loads, and **Preview** tells you what will change.

| You already have | You tick | What happens |
|---|---|---|
| pyRevit 7.x in `%APPDATA%\pyRevit-Master` | Revit 2021+ | Reused, and MCP is added |
| An older pyRevit in `%APPDATA%\pyRevit-Master` | Revit 2021+ | **Upgraded to 7.1.** Uninstall cannot bring the old version back |
| An older pyRevit in `%APPDATA%\pyRevit-Master` | Revit 2019-2020 only | Kept; a separate 6.5.5 is installed. Check Preview for notes |
| pyRevit in `%APPDATA%\pyRevit-6.5.5` | Revit 2019-2020 | Reused |
| pyRevit 7.x only | Revit 2019-2020 | 6.5.5 is added for those versions |
| pyRevit 7 in another folder, attached to all selected years | Agent only | Reuses the shared per-user installation |
| Other pyRevit folder in your account | Any ticked version | That version switches to the installer's pyRevit. The old folder is not deleted |
| pyRevit installed **for all users** | A version that loads it | **Blocked.** Untick the version, or ask an administrator to remove that pyRevit |

Revit versions you do not tick keep their current pyRevit. Your other extensions are not removed. With the Routes method, the installer changes the Routes settings to `localhost`, port 48884, with the core API off.

## Step 1: Download and check the file

From the **Releases** page, download `PyRevitMCP-Setup.exe`.

In PowerShell, in your download folder, run:

```powershell
Get-FileHash .\PyRevitMCP-Setup.exe -Algorithm SHA256
```

The result must match the SHA-256 value on the release page. If it differs, delete the file.

## Step 2: Close Revit and AI clients

1. Save your work and close **all** Revit windows.
2. Quit the AI clients you plan to connect. For Claude Desktop, right-click its icon near the clock (it may be behind the **^** arrow) and choose **Quit** — closing the window is not enough.

The installer refuses to continue while they are running.

## Step 3: Start the installer

Double-click `PyRevitMCP-Setup.exe`. Unpacking takes a moment.

The EXE is not code-signed, so Windows may show **"Windows protected your PC"**. Only after the hash in Step 1 matches, click **More info → Run anyway**. On a work computer, ask your IT team first.

An opening animation plays. Click it to skip.

![Opening animation](images/splash.png)

## Step 4: Choose your setup

![Install window](images/install.png)

**1. Revit versions.** Tick every version you want to connect. Only versions found on your PC are listed.

**2. MCP method** (Revit 2021 and newer):

| You tick | Result |
|---|---|
| **Agent MCP** (recommended by the author for newer Revit) | Entry `pyrevit`. Changes need Keep or Discard in Revit |
| **Routes** | Entry `pyrevit-routes`. Same tools as the 2019–2020 setup |

Revit 2019–2020 always use Routes.

**3. Connect AI clients.** Select **Claude Desktop**, **ChatGPT / Codex Desktop**, or **Antigravity Desktop / IDE**. You can select several. Setup writes local MCP settings directly and works offline.

ChatGPT and Codex Desktop share one selection and one user configuration file. Setup uses %USERPROFILE%\.codex\config.toml or the config.toml in CODEX_HOME if set. Close both apps before applying changes. Existing server names are preserved. If you used the older ChatGPT plugin and see duplicate tools, disable that plugin in the app.

## Step 5: Preview and install

1. Click **Preview** and read the planned changes. Nothing is changed yet.
2. If you see `CANNOT CONTINUE YET`, fix what it says (usually Revit or Claude still running) and preview again.
3. Click **Install**, then **Yes**.
4. Wait for **DONE**.

## Step 6: Start Revit, then your AI client

1. Start Revit and wait until pyRevit has loaded.
2. Open a project.
3. Start the AI client you selected.

## Step 7: Check the connection

**Claude Desktop:** open **Settings**, then the desktop-app page that shows **Local MCP servers** (its name differs between versions). You should see your entry. It does not appear in the online Connectors list.

**ChatGPT / Codex Desktop:** restart the app and open **Settings > MCP servers**. Look for `pyrevit` or `pyrevit-routes`. Use a local session on the Revit computer.

**Antigravity:** open **Customizations > Installed > MCP Servers** to check the selected servers.

## Step 8: First prompts

Start with read-only requests:

- "Check the Revit status."
- "List the levels in this model with their elevations. Read only."
- "How many walls are in this model? Don't change anything."
- "Show me the current view."

When you ask for changes, read your AI client's permission prompt before allowing it. With Agent MCP, also check the highlighted elements before choosing **Keep**.

## Several Revit sessions

**Routes** (`pyrevit-routes`) can work with several open Revit windows, one at a time:

- "List the Revit sessions."
- "Use Revit 2024." (If two windows have the same year, give the process id.)
- "Switch to Revit 2019."

If several are open and none is selected, nothing is sent to Revit. If the selected Revit closes, the MCP server does not switch to another one by itself. The selection is forgotten when your AI client restarts.

Launching a new Revit from an AI client while others are open may report that it is not ready. List the sessions and select it.

**Updating from v1.0.0:** run the new installer with the same choices. It updates an extension that the installer added earlier. An extension you added yourself is kept; rename or remove its folder first to get the new one. Then restart connected AI clients.

**Agent MCP** (`pyrevit`) has its own session selection built into pyRevit.

## Uninstall

Close Revit, quit connected AI clients, run the EXE and click **Uninstall...**. The installer keeps a record on your PC of what it added.

### Remove what this installer added

![Uninstall](images/uninstall.png)

- **MCP setup:** client entries, settings, extension and portable Python.
- **Also remove pyRevit:** also removes pyRevit versions this installer installed, and puts Revit back as before.

### Remove existing setup (installed another way)

![Remove existing setup](images/uninstall-existing.png)

Nothing is ticked. Tick only what you want gone, click **Preview**, then **Uninstall**. The MCP extension goes to the Recycle Bin. **Removing a pyRevit program cannot be undone** by the installer.

## Troubleshooting

| Problem | What to do |
|---|---|
| "Claude Desktop is running" | Quit from the tray. If it persists, end Claude in Task Manager or restart Windows |
| "Revit is running" | Close all Revit windows |
| "An older MCP extension without the security key is installed" | Rename or remove the folder shown, then install again |
| No server listed in Claude Desktop | Install again with Claude Desktop ticked. In Preview, note the config path, and compare it with the file opened by **Edit config** |
| `401 Unauthorized` | An AI client is still running an old server. Quit connected AI clients completely and reopen |
| "No active Revit document" | Open a project in Revit |
| Routes says `busy, did not answer` | Save your work, close any open Revit dialogs, and fully restart Revit. Open a project and use `list_revit_sessions` through the `pyrevit-routes` MCP entry. If you selected Agent MCP only, use `pyrevit` instead |
| Browser shows `Unauthorized` at `localhost:48884` | Expected. Routes only accepts requests with the secret key |
| No pyRevit tab in a Revit version | Run the installer again and tick that version |
| pyRevit files are "in use" | Quit connected AI clients, then try again |

When you report a problem, include the text from the installer window, your Revit version and the method you chose. Remove personal folder names, and **never share** the file `mcp_routes.key`.
