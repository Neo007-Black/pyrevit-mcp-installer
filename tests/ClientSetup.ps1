$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\Core.ps1')

$oldAppData = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
$sandbox = Join-Path $PSScriptRoot ('client-sandbox-' + [guid]::NewGuid().ToString('N'))
try {
    $env:APPDATA = Join-Path $sandbox 'roaming'
    $env:LOCALAPPDATA = Join-Path $sandbox 'local'
    New-Item -ItemType Directory -Force $env:APPDATA, $env:LOCALAPPDATA | Out-Null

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

    $plan = Get-InstallPlan ([int[]]@(2025)) $false $false $true $false $true $true
    $selected = @($plan.Steps | Where-Object { $_.Text -like 'Codex:*' -or $_.Text -like 'ChatGPT Desktop:*' })
    if ($selected.Count -ne 3) { throw "Expected 3 client steps, got $($selected.Count)." }
    foreach ($step in $selected) { & $step.Action $step.Data }

    $mcpPath = Join-Path (Get-Paths).ChatGPTMarketplace 'plugins\pyrevit-mcp-local\mcp.json'
    $mcp = Get-Content -LiteralPath $mcpPath -Raw | ConvertFrom-Json
    if ($mcp.mcpServers.pyrevit.command -ne (Get-Paths).ModernCli -or $mcp.mcpServers.pyrevit.type -ne 'stdio') {
        throw 'ChatGPT plugin did not point to the installed Agent MCP server.'
    }
    $state = Read-State
    if (@($state.codex).Count -ne 1 -or -not $state.chatgptPlugin -or -not $state.chatgptMarketplace) {
        throw 'Client installation was not recorded.'
    }

    $remove = Get-UninstallPlan $true $false
    $clientSteps = @($remove.Steps | Where-Object { $_.Text -like 'Codex:*' -or $_.Text -like 'ChatGPT Desktop:*' })
    if ($clientSteps.Count -ne 3) { throw "Expected 3 client removal steps, got $($clientSteps.Count)." }
    foreach ($step in $clientSteps) { & $step.Action $step.Data }
    $state = Read-State
    if (@($state.codex).Count -or $state.chatgptPlugin -or $state.chatgptMarketplace) {
        throw 'Client removal was not recorded.'
    }
    if (Test-Path -LiteralPath (Get-Paths).ChatGPTMarketplace) { throw 'Plugin folder remains.' }
    $script:McpExists = $true
    & $selected[0].Action $selected[0].Data
    if (@((Read-State).codex).Count) { throw 'An existing Codex entry was incorrectly claimed by the installer.' }
    'Client install and clean uninstall test passed.'
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocal
    if ((Test-Path -LiteralPath $sandbox) -and $sandbox.StartsWith($PSScriptRoot + '\')) {
        Remove-Item -LiteralPath $sandbox -Recurse -Force
    }
}
