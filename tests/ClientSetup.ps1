$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\Core.ps1')

$oldAppData = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
$oldProfile = $env:USERPROFILE
$oldCodexHome = $env:CODEX_HOME
$sandbox = Join-Path $PSScriptRoot ('client-sandbox-' + [guid]::NewGuid().ToString('N'))
try {
    $env:APPDATA = Join-Path $sandbox 'roaming'
    $env:LOCALAPPDATA = Join-Path $sandbox 'local'
    $env:USERPROFILE = Join-Path $sandbox 'profile'
    $env:CODEX_HOME = Join-Path $sandbox 'shared home'
    $agSharedConfig = Join-Path $env:USERPROFILE '.gemini\config\mcp_config.json'
    New-Item -ItemType Directory -Force $env:APPDATA, $env:LOCALAPPDATA, (Join-Path $env:USERPROFILE '.gemini\config') | Out-Null
    $agDesktopPaths = @(Get-AntigravityConfigPaths)
    if ($agDesktopPaths.Count -ne 1 -or $agDesktopPaths[0] -ne $agSharedConfig) {
        throw 'A desktop profile should register Antigravity once in the shared config.'
    }
    New-Item -ItemType Directory -Force (Join-Path $env:USERPROFILE '.gemini\antigravity-ide') | Out-Null
    Write-TextAtomic $agSharedConfig '{"mcpServers":{"other":{"command":"other.exe"}}}'

    function Get-RevitVersions { [pscustomobject]@{ Year = 2025; Kind = 'Modern' } }
    function Get-PyRevitVersion { '7.1.0.26319' }
    function Get-PyRevitAttachments { @() }
    function Get-Codex { throw 'Unexpected Codex CLI lookup' }
    function Get-ClaudeCode { throw 'Unexpected Claude CLI lookup' }

    # A working Agent installation only needs a desktop registration.
    $paths = Get-Paths
    function Get-PyRevitAttachments { [pscustomobject]@{ Year = 2025; Scope = 'User'; Folder = (Get-Paths).ModernHome } }
    Set-IniValue $paths.Config 'agent' 'enabled' 'true'
    Set-IniValue $paths.Config 'agent' 'policy' '"ask"'
    $only = Get-InstallPlan -Years @(2025) -UseOpenAI $true
    if ($only.Steps.Count -ne 1 -or $only.Steps[0].Text -notlike 'ChatGPT / Codex Desktop:*') {
        throw "Already configured Revit should only require a desktop entry: $($only.Steps.Text)"
    }
    $step = $only.Steps[0]
    & $step.Action $step.Data
    $again = Get-InstallPlan -Years @(2025) -UseOpenAI $true
    if ($again.Steps.Count -or $again.Problems.Count) { throw 'A fully configured desktop must need no changes.' }
    $undo = Get-UninstallPlan $true $false
    $undoEntry = @($undo.Steps | Where-Object { $_.Text -like 'ChatGPT / Codex Desktop:*' })[0]
    & $undoEntry.Action $undoEntry.Data
    Remove-Item -LiteralPath (Get-OpenAIConfigPath)
    Set-IniValue $paths.Config 'agent' 'enabled' 'false'
    $missing = Get-InstallPlan -Years @(2025) -UseOpenAI $true
    if ($missing.Steps.Count -ne 2 -or $missing.Steps[0].Text -notlike 'Agent MCP:*') { throw 'Missing Agent setup should be included.' }
    Set-IniValue $paths.Config 'agent' 'enabled' 'true'
    function Get-PyRevitAttachments { @() }
    $plan = Get-InstallPlan -Years @(2025) -UseOpenAI $true -UseAntigravity $true
    $selected = @($plan.Steps | Where-Object { $_.Text -match '^(ChatGPT / Codex Desktop|Antigravity):' })
    if ($selected.Count -ne 3) { throw "Expected three desktop steps, got $($selected.Count)." }
    $config = Get-OpenAIConfigPath
    if ((Test-Path -LiteralPath $config) -or $plan.Steps.Text -match 'WinGet|Claude Code|\bCLI\b') {
        throw 'Preview must not change config or plan a CLI.'
    }
    foreach ($step in $selected) { & $step.Action $step.Data }
    $entries = Edit-OpenAIConfig $config 'list'
    if ($entries.names -notcontains 'pyrevit') { throw 'Missing desktop MCP server.' }
    foreach ($agPath in @(Get-AntigravityConfigPaths)) {
        $ag = Get-Content -LiteralPath $agPath -Raw | ConvertFrom-Json
        if ($ag.mcpServers.pyrevit.command -ne (Get-Paths).ModernCli) {
            throw "Antigravity config did not point to the installed Agent MCP server: $agPath"
        }
    }
    $state = Read-State
    if (@($state.openai).Count -ne 1 -or @($state.antigravity).Count -ne 2 -or $state.chatgptPlugin -or $state.chatgptMarketplace) {
        throw 'Client installation was not recorded.'
    }

    $foundExisting = @(Get-ExistingSetup | Where-Object { $_.Kind -eq 'Antigravity' })
    if ($foundExisting.Count -ne 2) { throw "Expected 2 existing Antigravity items, got $($foundExisting.Count)." }

    $remove = Get-UninstallPlan $true $false
    $clientSteps = @($remove.Steps | Where-Object { $_.Text -like 'ChatGPT / Codex Desktop:*' -or $_.Text -like 'Antigravity:*' })
    if ($clientSteps.Count -ne 3) { throw "Expected 3 client removal steps, got $($clientSteps.Count)." }
    foreach ($step in $clientSteps) { & $step.Action $step.Data }
    $state = Read-State
    if (@($state.openai).Count -or @($state.antigravity).Count -or $state.chatgptPlugin -or $state.chatgptMarketplace) {
        throw 'Client removal was not recorded.'
    }
    foreach ($agPath in @(Get-AntigravityConfigPaths)) {
        $ag = Get-Content -LiteralPath $agPath -Raw | ConvertFrom-Json
        if ($ag.mcpServers.PSObject.Properties['pyrevit']) { throw "Antigravity entry remained in $agPath" }
    }
    $ag = Read-DesktopConfig $agSharedConfig
    if ($ag.mcpServers.other.command -ne 'other.exe') { throw 'An unrelated Antigravity entry was changed.' }
    $null = Set-DesktopServer $agSharedConfig 'pyrevit' 'my-pyrevit.exe' @('mcp')
    $agInstall = @($selected | Where-Object { $_.Text -like 'Antigravity:*' -and $_.Data.Path -eq $agSharedConfig })[0]
    & $agInstall.Action $agInstall.Data
    $ag = Read-DesktopConfig $agSharedConfig
    if ($ag.mcpServers.pyrevit.command -ne 'my-pyrevit.exe' -or @( (Read-State).antigravity ).Count) {
        throw 'The installer must leave a manually configured Antigravity pyRevit entry in place.'
    }
    if (@((Edit-OpenAIConfig $config 'list').names).Count) { throw 'Desktop server remained.' }
    if (Test-Path -LiteralPath (Get-Paths).ChatGPTMarketplace) { throw 'Unexpected plugin folder.' }
    $manual = "# keep this comment\r\n[projects.'test']\r\ntrust_level = 'trusted'\r\n[mcp_servers.pyrevit]\r\ncommand = 'manual.exe'\r\n".Replace('\r\n', [Environment]::NewLine)
    Write-TextAtomic $config $manual
    $both = Get-InstallPlan -Years @(2025) -UseOpenAI $true -ModernRoutes $true
    $openSteps = @($both.Steps | Where-Object { $_.Text -like 'ChatGPT / Codex Desktop:*' })
    if ($openSteps.Count -ne 1 -or $openSteps[0].Data.Server.Name -ne 'pyrevit-routes') { throw 'Only missing Routes should be added.' }
    foreach ($step in $openSteps + $openSteps) { & $step.Action $step.Data }
    $owned = @((Read-State).openai)
    if ($owned.Count -ne 1 -or $owned[0].name -ne 'pyrevit-routes') { throw 'Existing or duplicate entry claimed.' }
    $found = @(Get-ExistingSetup | Where-Object { $_.Kind -eq 'OpenAI' })
    if ($found.Count -ne 2) { throw 'Desktop MCP discovery failed.' }
    $remove = Get-UninstallPlan $true $false
    foreach ($step in $remove.Steps | Where-Object { $_.Text -like 'ChatGPT / Codex Desktop:*' }) { & $step.Action $step.Data }
    if ([IO.File]::ReadAllText($config) -cne $manual) { throw 'Manual settings were changed.' }
    $null = Edit-OpenAIConfig $config 'add' @{ Name = 'pyrevit-routes'; Command = 'original.exe'; Args = @('server.py') }
    $changed = [IO.File]::ReadAllText($config).Replace('original.exe', 'edited.exe')
    Write-TextAtomic $config $changed
    try {
        $null = Edit-OpenAIConfig $config 'remove' @{ Name = 'pyrevit-routes'; Command = 'original.exe'; Args = @('server.py') }
        throw 'Changed registration removed.'
    } catch {
        if ($_.Exception.Message -notmatch 'edited after setup') { throw }
    }
    if ([IO.File]::ReadAllText($config) -cne $changed) { throw 'Changed registration overwritten.' }
    Write-TextAtomic $config 'broken = ['
    $blocked = Get-InstallPlan -Years @(2025) -UseOpenAI $true
    if (-not ($blocked.Problems -match 'config.toml') -or [IO.File]::ReadAllText($config) -ne 'broken = [') {
        throw 'Invalid TOML must block the install without changes.'
    }

    # Claude Desktop: preserve manually configured entry and deduplicate recorded state.
    $desktopDir = Join-Path $env:APPDATA 'Claude'
    $desktopConfig = Join-Path $desktopDir 'claude_desktop_config.json'
    New-Item -ItemType Directory -Force $desktopDir | Out-Null
    Write-TextAtomic $desktopConfig '{"mcpServers":{"pyrevit":{"command":"manual-pyrevit.exe","args":["mcp"]}}}'
    function Get-DesktopConfigPaths { @($desktopConfig) }
    function Test-ClaudeDesktopRunning { $false }
    $desktopPlan = Get-InstallPlan -Years @(2025) -UseDesktop $true -ModernRoutes $true
    $desktopSteps = @($desktopPlan.Steps | Where-Object { $_.Text -like 'Claude Desktop:*' })
    if ($desktopSteps.Count -ne 2) { throw "Expected 2 Claude Desktop steps, got $($desktopSteps.Count)." }
    foreach ($step in $desktopSteps) { & $step.Action $step.Data }
    $dJson = Read-DesktopConfig $desktopConfig
    if ($dJson.mcpServers.pyrevit.command -ne 'manual-pyrevit.exe') {
        throw 'The installer must leave a manually configured Claude Desktop pyrevit entry in place.'
    }
    if (-not $dJson.mcpServers.PSObject.Properties['pyrevit-routes']) {
        throw 'Expected Claude Desktop pyrevit-routes entry to be added.'
    }
    $state = Read-State
    if (@($state.desktop).Count -ne 1 -or $state.desktop[0].name -ne 'pyrevit-routes') {
        throw 'Claude Desktop state should record only the newly added pyrevit-routes entry.'
    }
    # Re-running the same add step must not duplicate state entries.
    $routesAddStep = @($desktopSteps | Where-Object { $_.Data.Server.Name -eq 'pyrevit-routes' })[0]
    & $routesAddStep.Action $routesAddStep.Data
    if (@((Read-State).desktop).Count -ne 1) { throw 'Duplicate Claude Desktop state entry was recorded.' }
    Remove-DesktopServer $desktopConfig 'pyrevit-routes'
    $state = Read-State; $state.desktop = @(); Save-State $state

    # A recorded plugin from an older release can still be removed.
    function Get-Codex { 'codex-mock.exe' }
    New-Item -ItemType Directory -Force (Get-Paths).ChatGPTMarketplace | Out-Null
    # Existing setup discovery & removal plan for Codex and ChatGPT Desktop plugin/marketplace.
    function Read-CodexJson([string]$Cli, [string[]]$Arguments) {
        if ($Arguments -contains 'marketplace') { return [pscustomobject]@{ marketplaces = @([pscustomobject]@{ name = 'pyrevit-mcp-local' }) } }
        return [pscustomobject]@{ installed = @([pscustomobject]@{ pluginId = (Get-ChatGPTPluginId) }) }
    }
    $foundCodexItems = @(Get-ExistingSetup | Where-Object { $_.Kind -in 'ChatGPTPlugin', 'ChatGPTMarketplace' })
    if (@($foundCodexItems | Where-Object { $_.Kind -eq 'ChatGPTPlugin' }).Count -ne 1 -or
        @($foundCodexItems | Where-Object { $_.Kind -eq 'ChatGPTMarketplace' }).Count -ne 1) {
        throw 'Get-ExistingSetup did not discover Codex and ChatGPT Desktop plugin/marketplace items.'
    }
    $removeExisting = Get-ExistingRemovalPlan $foundCodexItems
    $pluginIdx = -1; $marketIdx = -1
    for ($idx = 0; $idx -lt $removeExisting.Steps.Count; $idx++) {
        if ($removeExisting.Steps[$idx].Text -like "*local plugin*") { $pluginIdx = $idx }
        if ($removeExisting.Steps[$idx].Text -like "*plugin marketplace*") { $marketIdx = $idx }
    }
    if ($pluginIdx -lt 0 -or $marketIdx -lt 0 -or $pluginIdx -gt $marketIdx) {
        throw 'Existing removal plan must remove ChatGPT Desktop plugin before its marketplace.'
    }

    'Desktop client setup and uninstall tests passed.'
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocal
    $env:USERPROFILE = $oldProfile
    $env:CODEX_HOME = $oldCodexHome
    if ((Test-Path -LiteralPath $sandbox) -and $sandbox.StartsWith($PSScriptRoot + '\')) {
        Remove-Item -LiteralPath $sandbox -Recurse -Force
    }
}
