param([string]$GodotPath = '', [switch]$PreviewOnly)
. (Join-Path $PSScriptRoot 'm04-workspace.ps1')
$projectRoot = Split-Path -Parent $PSScriptRoot
$engine = Get-M04Engine $projectRoot $GodotPath
$manifestPath = Join-Path $projectRoot 'reports\m04.1\baseline-manifest.json'
$initialCount = Assert-M04Baseline $projectRoot $manifestPath
$workspace = New-M04Workspace $projectRoot 'verify'
$logRoot = Join-Path $projectRoot ('reports\m04.1\runs\' + (Split-Path -Leaf $workspace))
New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
$legacyChecks = 0
$runs = @()
try {
    if (-not $PreviewOnly) {
        & (Join-Path $workspace 'tools\verify.ps1') -GodotPath $engine -LogDirectory $logRoot
        $expected = [ordered]@{
            'tests-core-integration'=49; 'tests-enemy'=28; 'tests-hud'=81; 'tests-depth'=24
            'tests-m02-combat'=30; 'tests-m02-audio'=6; 'tests-m02-ai'=30; 'tests-m02-hud'=65
            'tests-m02-protection'=45; 'tests-m03-resource'=1; 'tests-m03-protocol'=159
            'tests-m03-lab'=17; 'tests-m03-review'=50
        }
        foreach ($name in $expected.Keys) {
            $log = Get-Content -LiteralPath (Join-Path $logRoot "$name.log") -Raw -Encoding utf8
            $matches = [regex]::Matches($log, '(?m)^.*?:\s*(?:PASS,\s*)?(\d+) checks[,;]\s*(\d+) failures\s*$')
            if ($matches.Count -ne 1) { throw "Missing or ambiguous summary: $name" }
            $count = [int]$matches[0].Groups[1].Value
            $failed = [int]$matches[0].Groups[2].Value
            if ($count -ne $expected[$name] -or $failed -ne 0) { throw "Unexpected assertions: $name ($count/$failed)" }
            $legacyChecks += $count
            $runs += [ordered]@{name=$name; checks=$count; failures=$failed}
        }
        if ($legacyChecks -ne 585) { throw "Expected 585 legacy assertions, got $legacyChecks" }
    } else {
        $null = Invoke-M04Godot $engine @('--headless','--path',$workspace,'--editor','--quit-after','120') (Join-Path $logRoot 'import.log')
    }
    $artLog = Invoke-M04Godot $engine @('--headless','--path',$workspace,'--script','res://tests/test_m04_art.gd') (Join-Path $logRoot 'tests-m04-art.log')
    $match = [regex]::Match($artLog, '(?m)^M04 ART: (\d+) checks, (\d+) failures\s*$')
    if (-not $match.Success -or [int]$match.Groups[1].Value -lt 30 -or [int]$match.Groups[2].Value -ne 0) { throw 'Invalid M04 ART test summary.' }
    $null = Invoke-M04Godot $engine @('--headless','--path',$workspace,'res://scenes/art_preview.tscn','--fixed-fps','60','--quit-after','120') (Join-Path $logRoot 'preview-smoke.log')
    $finalCount = Assert-M04Baseline $projectRoot $manifestPath
    $summary = [ordered]@{
        stage='M04.1'; status='passed'; utc=[DateTime]::UtcNow.ToString('o'); engine=(& $engine --version | Out-String).Trim()
        workspace=$workspace; legacyChecks=$legacyChecks; legacyExecuted=(-not $PreviewOnly)
        artChecks=[int]$match.Groups[1].Value; failures=0; unchangedOriginalFiles=$finalCount; runs=$runs
        gpuExecuted=$false; note='GPU and visual review are separate checks.'
    }
    $summary | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $logRoot 'summary.json') -Encoding utf8
    Write-Host "M04.1 PASS: legacy=$legacyChecks, art=$($summary.artChecks), original files=$initialCount/$finalCount"
    Write-Host "Logs: $logRoot"
} catch {
    [ordered]@{stage='M04.1';status='failed';message=$_.Exception.Message;workspace=$workspace} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $logRoot 'failure.json') -Encoding utf8
    throw
}
