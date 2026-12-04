<#
.SYNOPSIS
  Membuat file peta offline (.pmtiles) untuk area kerja, dari data
  OpenStreetMap yang dibangun Protomaps. Hanya kotak area yang diunduh.

.EXAMPLE
  # Kotak: minLon,minLat,maxLon,maxLat  (ambil dari bboxfinder.com)
  .\tools\make_map.ps1 -BBox "139.70,35.65,139.75,35.69" -Out area.pmtiles

.NOTES
  - Butuh internet hanya saat membuat file ini (di PC).
  - Hasil disalin ke HP lalu diimpor lewat Pengaturan > Impor .pmtiles.
  - Peta (c) OpenStreetMap contributors, build oleh Protomaps.
#>
param(
  [Parameter(Mandatory = $true)][string]$BBox,
  [string]$Out = "area.pmtiles",
  [int]$MaxZoom = 15,
  [string]$Build = ""   # mis. 20261201; kosong = build terbaru
)

$ErrorActionPreference = "Stop"
$toolDir = Join-Path $PSScriptRoot "bin"
$exe = Join-Path $toolDir "pmtiles.exe"

# 1. Unduh CLI pmtiles (go-pmtiles) bila belum ada.
if (-not (Test-Path $exe)) {
  Write-Host "Mengunduh pmtiles CLI..."
  New-Item -ItemType Directory -Force $toolDir | Out-Null
  $rel = Invoke-RestMethod "https://api.github.com/repos/protomaps/go-pmtiles/releases/latest"
  $asset = $rel.assets | Where-Object { $_.name -match "Windows_x86_64\.zip$" } | Select-Object -First 1
  if (-not $asset) { throw "Aset Windows tidak ditemukan di rilis go-pmtiles." }
  $zip = Join-Path $toolDir "pmtiles.zip"
  Invoke-WebRequest $asset.browser_download_url -OutFile $zip
  Expand-Archive $zip -DestinationPath $toolDir -Force
  Remove-Item $zip
}

# 2. Cari build peta dunia terbaru dari Protomaps.
if (-not $Build) {
  $builds = Invoke-RestMethod "https://build-metadata.protomaps.dev/builds.json"
  $Build = ($builds | Sort-Object key -Descending | Select-Object -First 1).key -replace "\.pmtiles$", ""
}
$src = "https://build.protomaps.com/$Build.pmtiles"
Write-Host "Sumber: $src"

# 3. Ekstrak hanya kotak area kerja.
& $exe extract $src $Out "--bbox=$BBox" "--maxzoom=$MaxZoom"
if ($LASTEXITCODE -ne 0) { throw "pmtiles extract gagal." }

$size = (Get-Item $Out).Length / 1MB
Write-Host ("Selesai: {0} ({1:N1} MB). Salin ke HP lalu impor di aplikasi." -f $Out, $size)
