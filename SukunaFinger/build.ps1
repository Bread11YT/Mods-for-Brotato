Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = $PSScriptRoot
$outZip = Join-Path $root "bread11-SukunaFinger.zip"

if (Test-Path $outZip) { Remove-Item $outZip -Force }

$zip = [System.IO.Compression.ZipFile]::Open($outZip, [System.IO.Compression.ZipArchiveMode]::Create)
$baseLen = $root.Length + 1
Get-ChildItem (Join-Path $root "mods-unpacked") -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($baseLen).Replace('\', '/')
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $rel, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
}
$zip.Dispose()

Write-Host "Built: $outZip"
