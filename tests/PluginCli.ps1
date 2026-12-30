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
    # The CLI is an independent reader in this test only.
    $config = Get-OpenAIConfigPath
    $server = @{ Name = 'pyrevit'; Command = 'C:\example folder\pyrevit.exe'; Args = @('mcp') }
    $null = Edit-OpenAIConfig $config 'add' $server
    & $cli mcp get pyrevit | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Desktop configuration could not be read.' }
    $null = Edit-OpenAIConfig $config 'remove' $server
    'Codex configuration compatibility passed.'
} finally {
    $env:CODEX_HOME = $oldCodexHome
    $env:LOCALAPPDATA = $oldLocal
    if ((Test-Path -LiteralPath $sandbox) -and $sandbox.StartsWith($PSScriptRoot + '\')) {
        Remove-Item -LiteralPath $sandbox -Recurse -Force
    }
}
