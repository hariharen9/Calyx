# Downloads the SIL OFL variable fonts used by the four themes from google/fonts
# and writes static instances into assets/fonts/ (see tool/instance_fonts.py).
#
#   pwsh tool/fetch_fonts.ps1
#
# Requires python with fonttools: python -m pip install fonttools

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Split-Path -Parent $PSScriptRoot
$cache = Join-Path $env:TEMP 'calyx-fonts'
New-Item -ItemType Directory -Force -Path $cache | Out-Null

function Get-FontFile($dir, $name, $out) {
  $url = "https://raw.githubusercontent.com/google/fonts/main/$dir/$([uri]::EscapeDataString($name))"
  Invoke-WebRequest -Uri $url -OutFile (Join-Path $cache $out) -Headers @{ 'User-Agent' = 'calyx-build' } -TimeoutSec 120
}

Get-FontFile 'ofl/outfit'  'Outfit[wght].ttf'      'Outfit-var.ttf'
Get-FontFile 'ofl/figtree' 'Figtree[wght].ttf'     'Figtree-var.ttf'
Get-FontFile 'ofl/anton'   'Anton-Regular.ttf'     'Anton-Regular.ttf'
Get-FontFile 'ofl/archivo' 'Archivo[wdth,wght].ttf' 'Archivo-var.ttf'
Get-FontFile 'ofl/fredoka' 'Fredoka[wdth,wght].ttf' 'Fredoka-var.ttf'
Get-FontFile 'ofl/nunito'  'Nunito[wght].ttf'      'Nunito-var.ttf'

$lic = Join-Path $root 'assets\fonts\LICENSES'
New-Item -ItemType Directory -Force -Path $lic | Out-Null
foreach ($f in @(
    @('ofl/outfit', 'OFL.txt', 'OFL-Outfit.txt'),
    @('ofl/figtree', 'OFL.txt', 'OFL-Figtree.txt'),
    @('ofl/anton', 'OFL.txt', 'OFL-Anton.txt'),
    @('ofl/archivo', 'OFL.txt', 'OFL-Archivo.txt'),
    @('ofl/fredoka', 'OFL.txt', 'OFL-Fredoka.txt'),
    @('ofl/nunito', 'OFL.txt', 'OFL-Nunito.txt'))) {
  Get-FontFile $f[0] $f[1] $f[2]
  Copy-Item (Join-Path $cache $f[2]) (Join-Path $lic $f[2]) -Force
}

python (Join-Path $root 'tool\instance_fonts.py')
