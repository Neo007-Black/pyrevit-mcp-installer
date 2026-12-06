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
    'Client install and clean uninstall test passed.'
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocal
    $env:USERPROFILE = $oldProfile
    if ((Test-Path -LiteralPath $sandbox) -and $sandbox.StartsWith($PSScriptRoot + '\')) {
        Remove-Item -LiteralPath $sandbox -Recurse -Force
    }
}
