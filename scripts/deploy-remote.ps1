<#
.SYNOPSIS
    Incrementally deploys XYTools to a remote PC's WoW AddOns\XYTools folder via SMB robocopy.

.EXAMPLE
    .\scripts\deploy-remote.ps1

.EXAMPLE
    .\scripts\deploy-remote.ps1 -TargetPath "\\100.82.207.9\XYTools"

.EXAMPLE
    .\scripts\deploy-remote.ps1 -DryRun
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$TargetPath,

    [Parameter(Mandatory = $false)]
    [string]$AddonName = "XYTools",

    [switch]$DryRun,

    [switch]$Force
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceDir = Join-Path $repoRoot $AddonName
$localConfigPath = Join-Path $PSScriptRoot "remote.local.json"

if (-not (Test-Path -LiteralPath $sourceDir -PathType Container)) {
    throw "Addon source folder not found: $sourceDir"
}

if (-not $TargetPath) {
    if (Test-Path -LiteralPath $localConfigPath -PathType Leaf) {
        $cfg = Get-Content -LiteralPath $localConfigPath -Raw | ConvertFrom-Json
        if ($cfg -and $cfg.targetPath) {
            $TargetPath = [string]$cfg.targetPath
        }
    }
}

if (-not $TargetPath) {
    throw "No targetPath specified. Pass -TargetPath or create scripts\remote.local.json with { `"targetPath`": `"\\\\HOST\\XYTools`" }."
}

if (-not (Test-Path -LiteralPath $TargetPath -PathType Container)) {
    throw "Remote target path is not accessible: $TargetPath (verify Tailscale/LAN and Windows SMB credentials)"
}

# Safety check: refuse to mirror into a non-empty folder that does not look like XYTools
$existingItems = @(Get-ChildItem -LiteralPath $TargetPath -Force -ErrorAction SilentlyContinue)
$tocPath = Join-Path $TargetPath "$AddonName.toc"
if ($existingItems.Count -gt 0 -and -not (Test-Path -LiteralPath $tocPath -PathType Leaf) -and -not $Force) {
    throw "Safety check failed: $TargetPath is not empty and does not contain $AddonName.toc. Pass -Force to override."
}

$roboArgs = @(
    $sourceDir,
    $TargetPath,
    "/MIR",
    "/FFT",
    "/R:2",
    "/W:1",
    "/NP",
    "/NJH",
    "/NJS",
    "/XF", "*.bak", "*.tmp", ".DS_Store", "Thumbs.db"
)

if ($DryRun) {
    $roboArgs += "/L"
    Write-Host "[XYTools] Dry-run sync preview:" -ForegroundColor Yellow
}
else {
    Write-Host "[XYTools] Deploying $AddonName to $TargetPath ..." -ForegroundColor Cyan
}

& robocopy @roboArgs
$rc = $LASTEXITCODE

# Robocopy exit codes 0-7 indicate success (bits 0..2 = copied/extra/mismatched)
if ($rc -ge 8) {
    throw "robocopy failed with exit code $rc"
}

if ($DryRun) {
    Write-Host "[XYTools] Dry-run completed (robocopy exit code: $rc)." -ForegroundColor Yellow
}
else {
    Write-Host "[XYTools] Deploy succeeded (robocopy exit code: $rc). Type /reload in WoW!" -ForegroundColor Green
}
