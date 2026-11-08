[CmdletBinding()]
param(
    [string]$GodotPath = '',
    [string]$TemplateDirectory = '',
    [string]$OutputDirectory = 'builds\player-detail-final'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $GodotPath) { $GodotPath = Join-Path $projectRoot '.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' }
if (-not $TemplateDirectory) { $TemplateDirectory = Join-Path $projectRoot '.tools\godot\export_templates\4.7.2.stable' }
& (Join-Path $PSScriptRoot 'build-game-animations.ps1') -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory $OutputDirectory
$destination = if ([IO.Path]::IsPathRooted($OutputDirectory)) { $OutputDirectory } else { Join-Path $projectRoot $OutputDirectory }
$exe = Join-Path $destination 'ZeroBoundary.exe'
$test = Join-Path $projectRoot 'tests\test_player_visual_scale.gd'
$logs = Join-Path $projectRoot '.tools\player-detail'
$null = New-Item -ItemType Directory -Path $logs -Force
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$stdout = Join-Path $logs "$stamp-pack-stdout.log"
$stderr = Join-Path $logs "$stamp-pack-stderr.log"
$process = Start-Process -FilePath $GodotPath -ArgumentList @('--headless','--main-pack',('"' + $exe + '"'),'--script',('"' + $test + '"')) -WorkingDirectory $destination -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
$null = $process.Handle
if (-not $process.WaitForExit(50000)) { $process.Kill(); throw 'Embedded pack test timed out.' }
$output = [IO.File]::ReadAllText($stdout) + [IO.File]::ReadAllText($stderr)
if ($process.ExitCode -ne 0 -or $output -match '(ERROR:|WARNING:)' -or $output -notmatch 'PLAYER VISUAL SCALE: \d+ checks, 0 failures') { throw "Embedded pack test failed. See $stdout and $stderr" }
$output.Trim()
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\PLAYER-DETAIL.md') -Destination (Join-Path $destination 'Player-Detail.md')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\PLAYER-DETAIL.md') -Destination (Join-Path $destination '快速操作说明.md')
$record = [ordered]@{ exe=$exe; bytes=(Get-Item -LiteralPath $exe).Length; sha256=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash; pack_stdout=$stdout; pack_exit=$process.ExitCode }
$record | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logs "$stamp-build.json") -Encoding utf8
$record | ConvertTo-Json
