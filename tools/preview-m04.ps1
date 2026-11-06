param([string]$GodotPath = '')
. (Join-Path $PSScriptRoot 'm04-workspace.ps1')
$projectRoot = Split-Path -Parent $PSScriptRoot
$engine = Get-M04Engine $projectRoot $GodotPath
$manifestPath = Join-Path $projectRoot 'reports\m04.1\baseline-manifest.json'
$null = Assert-M04Baseline $projectRoot $manifestPath
$workspace = New-M04Workspace $projectRoot 'preview'
$logRoot = Join-Path $projectRoot ('reports\m04.1\runs\' + (Split-Path -Leaf $workspace))
New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
$null = Invoke-M04Godot $engine @('--headless','--path',$workspace,'--editor','--quit-after','120') (Join-Path $logRoot 'import.log')
Write-Host "M04.1 engineering preview. Workspace: $workspace"
Write-Host 'Controls: Left/Right = cargo, 1/2/3 = case, G = guides, N = neon annotation.'
& $engine --path $workspace 'res://scenes/art_preview.tscn' --log-file (Join-Path $logRoot 'preview-engine.log')
if ($LASTEXITCODE -ne 0) { throw "Preview exited with code $LASTEXITCODE" }
$null = Assert-M04Baseline $projectRoot $manifestPath
