[CmdletBinding()]
param(
    [string]$GodotPath = '',
    [string]$TemplateDirectory = '',
    [string]$OutputDirectory = 'builds\native-detail-final'
)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
if (-not $GodotPath) { $GodotPath = Join-Path $project '.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' }
$guide = Join-Path $project 'docs\NATIVE-DETAIL.md'
$suites = [ordered]@{
    'test_character_detail' = 'CHARACTER DETAIL'
    'test_weapon_detail' = 'WEAPON DETAIL'
    'test_weapon_orientation' = 'WEAPON ORIENTATION'
    'test_grip_silhouette' = 'GRIP SILHOUETTE'
}
& (Join-Path $PSScriptRoot 'build-game-animations.ps1') -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory $OutputDirectory
$destination = if ([IO.Path]::IsPathRooted($OutputDirectory)) { $OutputDirectory } else { Join-Path $project $OutputDirectory }
$exe = Join-Path $destination 'ZeroBoundary.exe'
$logs = Join-Path $project '.tools\native-detail'
$null = New-Item -ItemType Directory -Force -Path $logs
Push-Location -LiteralPath $destination
try {
    foreach ($suite in $suites.GetEnumerator()) {
        $script = Join-Path $project ("tests\" + $suite.Key + '.gd')
        $output = & $GodotPath --headless --main-pack $exe --script $script 2>&1
        $code = $LASTEXITCODE
        $output | Out-File -LiteralPath (Join-Path $logs ("pack-" + $suite.Key + ".log")) -Encoding utf8
        $summary = [regex]::Escape($suite.Value) + ': [1-9]\d* checks, 0 failures'
        if ($code -ne 0 -or $output -match '(ERROR:|WARNING:)' -or -not ($output -match $summary)) {
            throw "Embedded resource check failed: $($suite.Key)"
        }
        $output | Select-String -Pattern $summary
    }
} finally { Pop-Location }
Copy-Item -LiteralPath $guide -Destination (Join-Path $destination '快速操作说明.md') -Force
