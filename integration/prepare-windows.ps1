# The Windows Unity builder runs the pre-build shell hook in Cygwin. Run native
# Godot with Windows paths and a disposable project to keep Unity out of the ZIP.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = Split-Path -Parent $PSScriptRoot
$stage = Join-Path ([System.IO.Path]::GetTempPath()) ("snooker-" + [guid]::NewGuid().ToString('N'))
$game = Join-Path $stage 'game'
$pack = Join-Path $stage 'game.zip'
$hostPack = Join-Path $root 'integration\Unity\Host\game.zip'
$archive = Join-Path $stage 'godot.zip'
$release = 'https://github.com/godotengine/godot/releases/download/4.5.1-stable/Godot_v4.5.1-stable_win64.exe.zip'
$digest = 'defccc78669e644861b4247626b01ae362cd9f23975edf19c8bfd2eb1f6a1783'
New-Item -ItemType Directory -Path $game -Force | Out-Null
try {
    $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
    & $curl -fsSL --retry 3 $release -o $archive
    if ($LASTEXITCODE -ne 0) { throw 'Unable to download Godot 4.5.1 for Windows.' }
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $digest) {
        throw 'Godot archive checksum mismatch.'
    }
    [System.IO.Compression.ZipFile]::ExtractToDirectory($archive, $stage)
    $engine = Join-Path $stage 'Godot_v4.5.1-stable_win64_console.exe'
    foreach ($part in '*.gd','*.tscn','project.godot','export_presets.cfg') {
        Copy-Item -Path (Join-Path $root $part) -Destination $game -Recurse -Force
    }
    # In a redirected, non-interactive Windows worker, parallel font imports can
    # terminate the editor at the first face. Change only the disposable project.
    # The editor ignores override.cfg, so restore the original project before export.
    $settings = Join-Path $game 'project.godot'
    $sourceSettings = [System.IO.File]::ReadAllBytes($settings)
    [System.IO.File]::AppendAllText($settings, "`n[editor]`nimport/use_multiple_threads=false`n")
    & $engine --headless --path $game --editor --import
    if ($LASTEXITCODE -ne 0) { throw "Management import failed with exit code $LASTEXITCODE." }
    [System.IO.File]::WriteAllBytes($settings, $sourceSettings)
    & $engine --headless --path $game --export-pack Android $pack
    if ($LASTEXITCODE -ne 0) { throw 'Management export failed.' }
    $zip = [System.IO.Compression.ZipFile]::OpenRead($pack)
    try {
        foreach ($asset in 'project.binary','.godot/uid_cache.bin','table_port.gdc','real_roster.gdc','main.gdc') {
            $entry = $zip.GetEntry($asset)
            if ($null -eq $entry -or $entry.Length -eq 0) { throw "Missing from game.zip: $asset" }
        }
    } finally { $zip.Dispose() }
    Copy-Item -LiteralPath $pack -Destination $hostPack -Force
    Write-Output 'Prepared the Android management assets on Windows.'
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force
}
