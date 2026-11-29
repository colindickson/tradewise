<#
  Installs the newest Tradewise zip into the WoW Forever AddOns folder.

  It looks for the newest Tradewise*.zip in your Downloads folder (so
  "Tradewise (1).zip" from a repeat download works too), checks it, and
  replaces the Tradewise and CraftOrSell folders in AddOns with its contents.
  Your saved data lives in the WTF folder and is never touched.

  Usage:
    .\install-tradewise.ps1                      # newest zip in Downloads
    .\install-tradewise.ps1 -Zip D:\x\Tradewise.zip
    .\install-tradewise.ps1 -AddOns "E:\other\Interface\AddOns"
#>
param(
  [string]$Zip,
  [string]$AddOns = 'F:\games\World of Warcraft\_forever_\Interface\AddOns',
  [string]$Downloads
)

if (-not $Downloads) {
  # The real Downloads folder, even if it was moved (e.g. to another drive)
  try { $Downloads = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path } catch {}
  if (-not $Downloads) { $Downloads = Join-Path $env:USERPROFILE 'Downloads' }
}

$ErrorActionPreference = 'Stop'

function Fail($msg) { Write-Host "ERROR: $msg" -ForegroundColor Red; exit 1 }

function Get-TocVersion($toc) {
  if (-not (Test-Path $toc)) { return $null }
  $line = Select-String -Path $toc -Pattern '^##\s*Version:\s*(.+)$' | Select-Object -First 1
  if ($line) { return $line.Matches[0].Groups[1].Value.Trim() }
  return $null
}

function Get-FileList($dir) {
  if (-not (Test-Path $dir)) { return @() }
  Get-ChildItem -Path $dir -Recurse -File |
    ForEach-Object { $_.FullName.Substring($dir.Length).TrimStart('\') } |
    Sort-Object
}

# 1. Find the zip
if (-not $Zip) {
  $found = Get-ChildItem -Path $Downloads -Filter 'Tradewise*.zip' -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if (-not $found) { Fail "No Tradewise*.zip found in $Downloads. Download it first, or pass -Zip <path>." }
  $Zip = $found.FullName
}
if (-not (Test-Path $Zip)) { Fail "Zip not found: $Zip" }
if (-not (Test-Path $AddOns)) { Fail "AddOns folder not found: $AddOns" }

Write-Host "Zip:    $Zip  ($((Get-Item $Zip).LastWriteTime))"
Write-Host "AddOns: $AddOns"

# 2. Extract to a temp folder and check it
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("tradewise-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
  Expand-Archive -Path $Zip -DestinationPath $tmp -Force

  $newToc = Join-Path $tmp 'Tradewise\Tradewise.toc'
  if (-not (Test-Path $newToc)) { Fail "This zip has no Tradewise\Tradewise.toc. Is it the right file?" }

  $oldDir = Join-Path $AddOns 'Tradewise'
  $oldVer = Get-TocVersion (Join-Path $oldDir 'Tradewise.toc')
  $newVer = Get-TocVersion $newToc
  $oldFiles = Get-FileList $oldDir
  $newFiles = Get-FileList (Join-Path $tmp 'Tradewise')

  # 3. Replace each addon folder in the zip (Tradewise, CraftOrSell stub)
  foreach ($folder in Get-ChildItem -Path $tmp -Directory) {
    $dest = Join-Path $AddOns $folder.Name
    if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force }
    Copy-Item -Path $folder.FullName -Destination $dest -Recurse
    Write-Host "Installed $($folder.Name)"
  }
}
finally {
  Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

# 4. Tell the user whether /reload is enough
if ($oldVer) { Write-Host "Tradewise $oldVer -> $newVer" -ForegroundColor Green }
else { Write-Host "Tradewise $newVer installed" -ForegroundColor Green }

$added = $newFiles | Where-Object { $oldFiles -notcontains $_ }
if (-not $oldVer -or $added) {
  Write-Host "New files were added: restart the game (a /reload won't load them)." -ForegroundColor Yellow
  $added | ForEach-Object { Write-Host "  + $_" }
} else {
  Write-Host "No new files: type /reload in game." -ForegroundColor Green
}
