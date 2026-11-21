[CmdletBinding()]
param(
    [string]$GodotPath = '',
    [string]$TemplateDirectory = '',
    [string]$OutputDirectory = 'builds\vanguard-final'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $GodotPath) { $GodotPath = Join-Path $projectRoot '.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' }
if (-not $TemplateDirectory) { $TemplateDirectory = Join-Path $projectRoot '.tools\godot\export_templates\4.7.2.stable' }
$test = Join-Path $projectRoot 'tests\test_vanguard_appearance.gd'
$guide = Join-Path $projectRoot 'docs\VANGUARD-TRIAL.md'
foreach ($required in @($test, $guide)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Vanguard delivery input is missing: $required" }
}
# The base exporter copies resources into an isolated project, embeds its PCK,
# and verifies 180 frames of the final Windows EXE using the GPU renderer.
& (Join-Path $PSScriptRoot 'build-game-animations.ps1') -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory $OutputDirectory
$destination = if ([IO.Path]::IsPathRooted($OutputDirectory)) { [IO.Path]::GetFullPath($OutputDirectory) } else { [IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory)) }
$exe = Join-Path $destination 'ZeroBoundary.exe'
$logs = Join-Path $projectRoot '.tools\vanguard'
$null = New-Item -ItemType Directory -Path $logs -Force
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$stdout = Join-Path $logs "$stamp-pack-stdout.log"
$stderr = Join-Path $logs "$stamp-pack-stderr.log"
# Run an external test script against only the built executable's resources.
# Its successful source-project run cannot hide a missing export dependency.
$process = Start-Process -FilePath $GodotPath -ArgumentList @('--headless','--main-pack',('"' + $exe + '"'),'--script',('"' + $test + '"')) -WorkingDirectory $destination -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
$null = $process.Handle
if (-not $process.WaitForExit(50000)) {
    $process.Kill()
    throw "Embedded Vanguard pack test timed out. See $stdout and $stderr"
}
$output = [IO.File]::ReadAllText($stdout) + [IO.File]::ReadAllText($stderr)
if ($process.ExitCode -ne 0 -or $output -match '(ERROR:|WARNING:)' -or $output -notmatch 'VANGUARD APPEARANCE: \d+ checks, 0 failures') {
    throw "Embedded Vanguard pack test failed. See $stdout and $stderr"
}
$output.Trim()
Copy-Item -LiteralPath $guide -Destination (Join-Path $destination 'VANGUARD-TRIAL.md')
Copy-Item -LiteralPath $guide -Destination (Join-Path $destination '快速操作说明.md')
$record = [ordered]@{
    exe = $exe
    bytes = (Get-Item -LiteralPath $exe).Length
    sha256 = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    pack_stdout = $stdout
    pack_stderr = $stderr
    pack_exit = $process.ExitCode
}
$record | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logs "$stamp-build.json") -Encoding utf8
$record | ConvertTo-Json
