Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-M04Engine([string]$ProjectRoot, [string]$GodotPath) {
    if (-not $GodotPath) { $GodotPath = Join-Path $ProjectRoot '.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' }
    if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) { throw "Godot executable not found: $GodotPath" }
    return (Resolve-Path -LiteralPath $GodotPath).Path
}

function Assert-M04Baseline([string]$ProjectRoot, [string]$ManifestPath) {
    $record = Get-Content -LiteralPath $ManifestPath -Raw -Encoding utf8 | ConvertFrom-Json
    $checked = 0
    foreach ($item in $record.files) {
        $relative = [string]$item.path
        if ([IO.Path]::IsPathRooted($relative) -or $relative.Split('/') -contains '..') { throw 'Unsafe baseline path.' }
        $path = Join-Path $ProjectRoot $relative
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Baseline file missing: $relative" }
        if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $item.sha256) { throw "Baseline file changed: $relative" }
        $checked++
    }
    if ($checked -ne 337) { throw "Incomplete M04 baseline: expected 337, got $checked files." }
    return $checked
}

function New-M04Workspace([string]$ProjectRoot, [string]$Purpose) {
    $stamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-fff') + '-' + [Guid]::NewGuid().ToString('N').Substring(0, 6)
    $destination = Join-Path $ProjectRoot ".tools\m04-validation\$Purpose-$stamp"
    New-Item -ItemType Directory -Path $destination -ErrorAction Stop | Out-Null
    $excluded = @('.git', '.godot', '.tools', 'builds')
    # Do not traverse excluded directories, including growing validation copies.
    $pending = New-Object 'System.Collections.Generic.Queue[string]'
    $pending.Enqueue($ProjectRoot)
    while ($pending.Count -gt 0) {
        $directory = $pending.Dequeue()
        foreach ($entry in Get-ChildItem -LiteralPath $directory -Force) {
            $relative = $entry.FullName.Substring($ProjectRoot.Length + 1)
            if (($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Reparse points require explicit review: $relative" }
            if ($entry.PSIsContainer) {
                if ($directory -eq $ProjectRoot -and $excluded -contains $entry.Name) { continue }
                if ($relative -eq 'reports\m04.1') { continue }
                $pending.Enqueue($entry.FullName)
            } else {
                $target = Join-Path $destination $relative
                New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
                Copy-Item -LiteralPath $entry.FullName -Destination $target -ErrorAction Stop
            }
        }
    }
    return $destination
}

function Invoke-M04Godot([string]$Engine, [string[]]$Arguments, [string]$LogPath) {
    $output = & $Engine @Arguments 2>&1
    $exitCode = $LASTEXITCODE
    New-Item -ItemType Directory -Path (Split-Path -Parent $LogPath) -Force | Out-Null
    $output | Set-Content -LiteralPath $LogPath -Encoding utf8
    if ($exitCode -ne 0 -or @($output | Where-Object { "$_" -match '(SCRIPT ERROR:|ERROR:|WARNING:)' }).Count -gt 0) {
        throw "Godot check failed (exit $exitCode): $LogPath"
    }
    return ($output -join "`n")
}
