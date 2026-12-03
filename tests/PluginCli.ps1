$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\Core.ps1')

$cli = Get-Codex
if (-not $cli) { throw 'Codex CLI is needed for this integration test.' }
$oldCodexHome = $env:CODEX_HOME
$oldLocal = $env:LOCALAPPDATA
$sandbox = Join-Path $PSScriptRoot ('plugin-sandbox-' + [guid]::NewGuid().ToString('N'))
try {
    $env:CODEX_HOME = Join-Path $sandbox 'codex-home'
    $env:LOCALAPPDATA = Join-Path $sandbox 'local'
    New-Item -ItemType Directory -Force $env:CODEX_HOME, $env:LOCALAPPDATA | Out-Null
    & $cli mcp add pyrevit -- 'C:\example\pyrevit.exe' mcp | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Adding the Codex MCP server failed.' }
    & $cli mcp get pyrevit | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Codex MCP server was not registered.' }
    & $cli mcp remove pyrevit | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Removing the Codex MCP server failed.' }
    $servers = @([pscustomobject]@{ Name = 'pyrevit'; Command = 'C:\example\pyrevit.exe'; Args = @('mcp') })
    Write-ChatGPTPlugin $servers
    $root = (Get-Paths).ChatGPTMarketplace
    $before = Read-CodexJson $cli @('plugin', 'marketplace', 'list', '--json')
    if ($null -eq $before.marketplaces) { throw 'Could not parse Codex marketplace JSON.' }
    & $cli plugin marketplace add $root | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Adding the local plugin marketplace failed.' }
    & $cli plugin add (Get-ChatGPTPluginId) | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Installing the local plugin failed.' }
    $list = Read-CodexJson $cli @('plugin', 'list', '--json')
    if (-not @($list.installed | Where-Object { $_.pluginId -eq (Get-ChatGPTPluginId) }).Count) {
        throw 'Local plugin was not installed.'
    }
    & $cli plugin remove (Get-ChatGPTPluginId) | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Removing the local plugin failed.' }
    & $cli plugin marketplace remove pyrevit-mcp-local | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Removing the local plugin marketplace failed.' }
    'Codex MCP and local plugin CLI integration passed.'
} finally {
    $env:CODEX_HOME = $oldCodexHome
    $env:LOCALAPPDATA = $oldLocal
    if ((Test-Path -LiteralPath $sandbox) -and $sandbox.StartsWith($PSScriptRoot + '\')) {
        Remove-Item -LiteralPath $sandbox -Recurse -Force
    }
}
