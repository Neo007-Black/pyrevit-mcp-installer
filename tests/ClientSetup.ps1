$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\Core.ps1')

$oldAppData = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
$oldProfile = $env:USERPROFILE
$sandbox = Join-Path $PSScriptRoot ('client-sandbox-' + [guid]::NewGuid().ToString('N'))
try {
    $env:APPDATA = Join-Path $sandbox 'roaming'
    $env:LOCALAPPDATA = Join-Path $sandbox 'local'
    $env:USERPROFILE = Join-Path $sandbox 'profile'
    $agSharedConfig = Join-Path $env:USERPROFILE '.gemini\config\mcp_config.json'
    New-Item -ItemType Directory -Force $env:APPDATA, $env:LOCALAPPDATA, (Join-Path $env:USERPROFILE '.gemini\antigravity-cli') | Out-Null
    $agCliPaths = @(Get-AntigravityConfigPaths)
    if ($agCliPaths.Count -ne 1 -or $agCliPaths[0] -ne $agSharedConfig) {
        throw 'A CLI-only profile should register Antigravity once in the shared config.'
    }
    New-Item -ItemType Directory -Force (Join-Path $env:USERPROFILE '.gemini\antigravity-ide') | Out-Null
    Write-TextAtomic $agSharedConfig '{"mcpServers":{"other":{"command":"other.exe"}}}'

    function Get-RevitVersions { [pscustomobject]@{ Year = 2025; Kind = 'Modern' } }
    function Get-PyRevitVersion { '7.1.0.26319' }
    function Get-PyRevitAttachments { @() }
    function Get-Codex { 'codex-mock.exe' }
    function Read-CodexJson([string]$Cli, [string[]]$Arguments) {
        if ($Arguments -contains 'marketplace') { return [pscustomobject]@{ marketplaces = @() } }
        return [pscustomobject]@{ installed = @() }
    }
    $script:Calls = @()
    $script:McpExists = $false
    function Invoke-Tool([string]$File, [string[]]$Arguments, [switch]$AllowFailure) {
        $script:Calls += ,@($Arguments)
        $code = if ($Arguments[0] -eq 'mcp' -and $Arguments[1] -eq 'get' -and -not $script:McpExists) { 1 } else { 0 }
        [pscustomobject]@{ ExitCode = $code; Output = '' }
    }

    $plan = Get-InstallPlan ([int[]]@(2025)) $false $false $true $false $true $true $true
    $selected = @($plan.Steps | Where-Object { $_.Text -like 'Codex:*' -or $_.Text -like 'ChatGPT Desktop:*' -or $_.Text -like 'Antigravity:*' })
    if ($selected.Count -ne 5) { throw "Expected 5 client steps, got $($selected.Count)." }
    foreach ($step in $selected) { & $step.Action $step.Data }

    $mcpPath = Join-Path (Get-Paths).ChatGPTMarketplace 'plugins\pyrevit-mcp-local\mcp.json'
    $mcp = Get-Content -LiteralPath $mcpPath -Raw | ConvertFrom-Json
    if ($mcp.mcpServers.pyrevit.command -ne (Get-Paths).ModernCli -or $mcp.mcpServers.pyrevit.type -ne 'stdio') {
        throw 'ChatGPT plugin did not point to the installed Agent MCP server.'
    }
    foreach ($agPath in @(Get-AntigravityConfigPaths)) {
        $ag = Get-Content -LiteralPath $agPath -Raw | ConvertFrom-Json
        if ($ag.mcpServers.pyrevit.command -ne (Get-Paths).ModernCli) {
            throw "Antigravity config did not point to the installed Agent MCP server: $agPath"
        }
    }
    $state = Read-State
    if (@($state.codex).Count -ne 1 -or @($state.antigravity).Count -ne 2 -or -not $state.chatgptPlugin -or -not $state.chatgptMarketplace) {
        throw 'Client installation was not recorded.'
    }

    $foundExisting = @(Get-ExistingSetup | Where-Object { $_.Kind -eq 'Antigravity' })
    if ($foundExisting.Count -ne 2) { throw "Expected 2 existing Antigravity items, got $($foundExisting.Count)." }

    $remove = Get-UninstallPlan $true $false
    $clientSteps = @($remove.Steps | Where-Object { $_.Text -like 'Codex:*' -or $_.Text -like 'ChatGPT Desktop:*' -or $_.Text -like 'Antigravity:*' })
    if ($clientSteps.Count -ne 5) { throw "Expected 5 client removal steps, got $($clientSteps.Count)." }
    foreach ($step in $clientSteps) { & $step.Action $step.Data }
    $state = Read-State
    if (@($state.codex).Count -or @($state.antigravity).Count -or $state.chatgptPlugin -or $state.chatgptMarketplace) {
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
    if (Test-Path -LiteralPath (Get-Paths).ChatGPTMarketplace) { throw 'Plugin folder remains.' }
    $script:McpExists = $true
    & $selected[0].Action $selected[0].Data
    if (@((Read-State).codex).Count) { throw 'An existing Codex entry was incorrectly claimed by the installer.' }

    # Claude Desktop: preserve manually configured entry and deduplicate recorded state.
    $desktopDir = Join-Path $env:APPDATA 'Claude'
    $desktopConfig = Join-Path $desktopDir 'claude_desktop_config.json'
    New-Item -ItemType Directory -Force $desktopDir | Out-Null
    Write-TextAtomic $desktopConfig '{"mcpServers":{"pyrevit":{"command":"manual-pyrevit.exe","args":["mcp"]}}}'
    function Get-DesktopConfigPaths { @($desktopConfig) }
    function Test-ClaudeDesktopRunning { $false }
    $desktopPlan = Get-InstallPlan ([int[]]@(2025)) $true $false $true $true $false $false $false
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

    # ChatGPT Desktop: incremental merge keeps prior server entries in mcp.json.
    $srvAgent = @([pscustomobject]@{ Name = 'pyrevit'; Command = 'agent.exe'; Args = @('mcp') })
    $srvRoutes = @([pscustomobject]@{ Name = 'pyrevit-routes'; Command = 'python.exe'; Args = @('main.py') })
    Write-ChatGPTPlugin $srvAgent
    Write-ChatGPTPlugin $srvRoutes
    $mergedPath = Join-Path (Get-Paths).ChatGPTMarketplace 'plugins\pyrevit-mcp-local\mcp.json'
    $merged = Get-Content -LiteralPath $mergedPath -Raw | ConvertFrom-Json
    if (-not $merged.mcpServers.PSObject.Properties['pyrevit'] -or -not $merged.mcpServers.PSObject.Properties['pyrevit-routes']) {
        throw 'Write-ChatGPTPlugin did not preserve existing mcpServers entries on incremental install.'
    }
    Remove-Item -LiteralPath (Get-Paths).ChatGPTMarketplace -Recurse -Force

    # ChatGPT Desktop: partial failure (folder created, marketplace not registered) must not block retry and cleans up.
    $partialPlan = Get-InstallPlan ([int[]]@(2025)) $false $false $true $false $false $true $false
    $createStep = @($partialPlan.Steps | Where-Object { $_.Text -eq 'ChatGPT Desktop: create a local pyRevit MCP plugin' })[0]
    & $createStep.Action $createStep.Data
    if (-not (Read-State).chatgptFolder -or -not (Test-Path -LiteralPath (Get-Paths).ChatGPTMarketplace)) {
        throw 'Partial ChatGPT Desktop plugin folder creation was not recorded.'
    }
    $retryPlan = Get-InstallPlan ([int[]]@(2025)) $false $false $true $false $false $true $false
    if (@($retryPlan.Problems | Where-Object { $_ -like '*ChatGPT plugin folder already exists*' }).Count) {
        throw 'A partial ChatGPT Desktop folder recorded by this installer must not block retry.'
    }
    $savedCodexFn = ${function:Get-Codex}
    function Get-Codex { $null }
    $cleanupPlan = Get-UninstallPlan $true $false
    ${function:Get-Codex} = $savedCodexFn
    $folderStep = @($cleanupPlan.Steps | Where-Object { $_.Text -eq 'ChatGPT Desktop: remove the local plugin folder' })
    if ($folderStep.Count -ne 1) { throw 'Expected partial ChatGPT plugin folder cleanup step even without Codex CLI.' }
    & $folderStep[0].Action $folderStep[0].Data
    if ((Read-State).chatgptFolder -or (Test-Path -LiteralPath (Get-Paths).ChatGPTMarketplace)) {
        throw 'Partial ChatGPT plugin folder was not cleaned up.'
    }

    # Existing setup discovery & removal plan for Codex and ChatGPT Desktop plugin/marketplace.
    function Read-CodexJson([string]$Cli, [string[]]$Arguments) {
        if ($Arguments -contains 'marketplace') { return [pscustomobject]@{ marketplaces = @([pscustomobject]@{ name = 'pyrevit-mcp-local' }) } }
        return [pscustomobject]@{ installed = @([pscustomobject]@{ pluginId = (Get-ChatGPTPluginId) }) }
    }
    $foundCodexItems = @(Get-ExistingSetup | Where-Object { $_.Kind -in 'Codex', 'ChatGPTPlugin', 'ChatGPTMarketplace' })
    if (@($foundCodexItems | Where-Object { $_.Kind -eq 'Codex' }).Count -lt 1 -or
        @($foundCodexItems | Where-Object { $_.Kind -eq 'ChatGPTPlugin' }).Count -ne 1 -or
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

    # Simulate a clean profile without running any real installers or clients.
    $script:Bins = @{}
    $script:Downloads = @()
    function Get-ClaudeCode { $script:Bins['Anthropic.ClaudeCode'] }
    function Get-Codex { $script:Bins['OpenAI.Codex'] }
    function Get-AntigravityCli { $script:Bins['Google.AntigravityCLI'] }
    function Get-WinGet { 'winget-test.exe' }
    function Invoke-Tool([string]$File, [string[]]$Arguments, [switch]$AllowFailure) {
        if ($File -eq 'winget-test.exe') {
            if ($Arguments[0] -ne 'install' -or $Arguments[1] -ne '--id' -or $Arguments -notcontains '--exact') {
                throw 'Expected a WinGet install with an exact package ID.'
            }
            $id = $Arguments[2]
            $script:Downloads += $id
            $script:Bins[$id] = "$id.exe"
        } elseif (-not $script:Bins.ContainsValue($File)) {
            throw "Unknown CLI: $File"
        }
        $code = if ($Arguments[1] -eq 'get') { 1 } else { 0 }
        [pscustomobject]@{ ExitCode = $code; StdOut = 'test version' }
    }
    Remove-DesktopServer $agSharedConfig pyrevit
    $selection = @{ Years = @(2025); UseCode = $true; UseCodex = $true; UseAgy = $true }
    $fresh = Get-InstallPlan @selection
    $downloadSteps = @($fresh.Steps | Where-Object { $_.Data.WinGet })
    if ($downloadSteps.Count -ne 3 -or $script:Downloads.Count) { throw 'Preview must only list the three downloads.' }
    $cliSteps = @($fresh.Steps | Where-Object { $_.Data.WinGet -or $_.Text -match '^(Claude Code|Codex|Antigravity):' })
    if ($cliSteps.Count -ne 6) { throw 'Expected three installs and three registrations.' }
    foreach ($step in $cliSteps) { & $step.Action $step.Data }
    if (($script:Downloads -join ',') -ne 'Anthropic.ClaudeCode,OpenAI.Codex,Google.AntigravityCLI') {
        throw 'Incorrect WinGet package IDs.'
    }
    $state = Read-State
    if ($state.code -notcontains 'pyrevit' -or $state.codex -notcontains 'pyrevit' -or
        $state.antigravity.path -notcontains $agSharedConfig) { throw 'Missing first-install MCP connections.' }
    foreach ($step in $downloadSteps) { & $step.Action $step.Data }
    if ($script:Downloads.Count -ne 3) { throw 'Retry reinstalled an existing CLI.' }
    function Get-WinGet { $null }
    $retry = Get-InstallPlan @selection
    if ($retry.Problems -match 'WinGet' -or @($retry.Steps | Where-Object { $_.Data.WinGet }).Count) {
        throw 'Existing clients should work offline.'
    }
    $script:Bins.Clear()
    function Invoke-Tool { throw 'offline test' }
    try {
        Invoke-InstallPlan ([pscustomobject]@{ Steps = $cliSteps })
        throw 'Expected an install failure.'
    } catch {
        if ($_.Exception.Message -notlike '*Anthropic.ClaudeCode*offline test*') { throw }
    }
    $blocked = Get-InstallPlan @selection
    if (@($blocked.Problems | Where-Object { $_ -match 'WinGet' }).Count -ne 3) { throw 'Missing WinGet checks.' }
    $offline = Get-InstallPlan @(2025) $false $false
    if ($offline.Problems -match 'WinGet') { throw 'Unselected clients must not require WinGet.' }
    'Client install and clean uninstall test passed.'
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocal
    $env:USERPROFILE = $oldProfile
    if ((Test-Path -LiteralPath $sandbox) -and $sandbox.StartsWith($PSScriptRoot + '\')) {
        Remove-Item -LiteralPath $sandbox -Recurse -Force
    }
}
