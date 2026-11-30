# Installeert deze addon (dev-versie) in WoW Forever op deze computer.
# Het echte script is gedeeld door alle Carefree-addons: C:\Dev\werkplek\addons\install-addon.ps1
# Gebruik: powershell -NoProfile -ExecutionPolicy Bypass -File tools\install.ps1 [-Quiet]
param([switch]$Quiet)
$repo = Split-Path -Parent $PSScriptRoot
$shared = Join-Path (Split-Path -Parent $repo) 'werkplek\addons\install-addon.ps1'
if (-not (Test-Path -LiteralPath $shared)) {
	Write-Output "install: werkplek niet gevonden naast deze repo. Eenmalig: gh repo clone PerthosHub/werkplek C:\Dev\werkplek"
	exit 0
}
& $shared -Repo $repo -Quiet:$Quiet
exit $LASTEXITCODE