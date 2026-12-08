# Copies the Core and the Modules (every folder holding a <folder>.toc; without tests, docs, Markdown, .git files
# and scripts) into the WoW Forever AddOns folder, and deletes the old
# stand-alone BetaCarrot and UwUnravelator folders there so nothing runs twice.
#   powershell -ExecutionPolicy Bypass -File install.ps1
param(
  [string]$AddOns = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns"
)
$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$skipDirs = @("tests", "docs")

if (-not (Test-Path $AddOns)) { throw "AddOns folder not found: $AddOns" }

# The Core and every Module: each folder of the repo that holds a <folder>.toc.
$folders = Get-ChildItem -Directory $root | Where-Object { Test-Path (Join-Path $_.FullName "$($_.Name).toc") } |
  ForEach-Object { $_.Name }
foreach ($addon in $folders) {
  $src = Join-Path $root $addon
  $target = Join-Path $AddOns $addon
  if (Test-Path $target) { Remove-Item -Recurse -Force $target }
  New-Item -ItemType Directory -Force $target | Out-Null
  foreach ($item in Get-ChildItem $src) {
    if ($item.Name.StartsWith(".")) { continue }
    if ($item.PSIsContainer) {
      if ($skipDirs -contains $item.Name) { continue }
      Copy-Item -Recurse $item.FullName (Join-Path $target $item.Name)
    } elseif ($item.Extension -eq ".toc" -or $item.Extension -eq ".lua") {
      Copy-Item $item.FullName $target
    }
  }
  Write-Host "$addon installed to $target"
}

foreach ($old in "BetaCarrot", "UwUnravelator") {
  $path = Join-Path $AddOns $old
  if (Test-Path $path) {
    Remove-Item -Recurse -Force $path
    Write-Host "Deleted the old $old folder ($path) - it lives on as OmnyForever_$old."
  }
}
