<#
.SYNOPSIS
    Creates or removes a Windows directory junction linking XYTools into a WoW AddOns folder.

.EXAMPLE
    .\scripts\link-addon.ps1 -AddOnsPath "D:\World of Warcraft\_forever_\Interface\AddOns"

.EXAMPLE
    .\scripts\link-addon.ps1 -AddOnsPath "D:\World of Warcraft\_retail_\Interface\AddOns" -Unlink

.EXAMPLE
    .\scripts\link-addon.ps1
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$AddOnsPath,

    [Parameter(Mandatory = $false)]
    [string]$AddonName = "XYTools",

    [switch]$Unlink,

    [switch]$Force
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceDir = Join-Path $repoRoot $AddonName

if (-not (Test-Path -LiteralPath $sourceDir -PathType Container)) {
    throw "Addon source folder not found: $sourceDir"
}

if (-not $AddOnsPath) {
    $candidates = @()
    $drives = @("C:", "D:", "E:", "F:", "G:")
    $baseFolders = @(
        "World of Warcraft",
        "Program Files (x86)\World of Warcraft",
        "Program Files\World of Warcraft",
        "Games\World of Warcraft",
        "Battle.net\World of Warcraft"
    )
    $flavors = @("_forever_", "_camelot_", "_classic_era_", "_classic_", "_retail_", "_ptr_")

    foreach ($drive in $drives) {
        foreach ($base in $baseFolders) {
            $wowRoot = Join-Path $drive $base
            if (Test-Path -LiteralPath $wowRoot -PathType Container) {
                foreach ($flavor in $flavors) {
                    $p = Join-Path $wowRoot "$flavor\Interface\AddOns"
                    if (Test-Path -LiteralPath $p -PathType Container) {
                        $candidates += $p
                    }
                }
            }
        }
    }

    if ($candidates.Count -eq 1) {
        $AddOnsPath = $candidates[0]
        Write-Host "[XYTools] Auto-detected AddOns folder: $AddOnsPath" -ForegroundColor Cyan
    }
    elseif ($candidates.Count -gt 1) {
        Write-Host "[XYTools] Multiple WoW AddOns folders detected:" -ForegroundColor Yellow
        for ($i = 0; $i -lt $candidates.Count; $i++) {
            Write-Host "  [$($i + 1)] $($candidates[$i])"
        }
        $choice = Read-Host "Enter number (1-$($candidates.Count)) or paste custom AddOns path"
        if ($choice -match '^\d+$') {
            $idx = [int]$choice - 1
            if ($idx -ge 0 -and $idx -lt $candidates.Count) {
                $AddOnsPath = $candidates[$idx]
            }
            else {
                throw "Invalid selection: $choice"
            }
        }
        else {
            $AddOnsPath = $choice.Trim('"')
        }
    }
    else {
        $AddOnsPath = (Read-Host "Enter your WoW Interface\AddOns folder path").Trim('"')
    }
}

if (-not (Test-Path -LiteralPath $AddOnsPath -PathType Container)) {
    throw "Target AddOns folder does not exist: $AddOnsPath"
}

$targetLink = Join-Path $AddOnsPath $AddonName

if ($Unlink) {
    if (-not (Test-Path -LiteralPath $targetLink)) {
        Write-Host "[XYTools] Nothing to unlink at: $targetLink" -ForegroundColor Yellow
        exit 0
    }
    $item = Get-Item -LiteralPath $targetLink -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        # Remove junction without touching source files
        [System.IO.Directory]::Delete($targetLink, $false)
        Write-Host "[XYTools] Unlinked junction: $targetLink" -ForegroundColor Green
    }
    else {
        throw "Refusing to delete non-junction directory: $targetLink"
    }
    exit 0
}

if (Test-Path -LiteralPath $targetLink) {
    $existing = Get-Item -LiteralPath $targetLink -Force
    if ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        [System.IO.Directory]::Delete($targetLink, $false)
        Write-Host "[XYTools] Replaced existing junction: $targetLink" -ForegroundColor Yellow
    }
    elseif ($Force) {
        Remove-Item -LiteralPath $targetLink -Recurse -Force
        Write-Host "[XYTools] Removed existing folder (-Force): $targetLink" -ForegroundColor Yellow
    }
    else {
        throw "A real folder already exists at $targetLink. Back it up or re-run with -Force."
    }
}

New-Item -ItemType Junction -Path $targetLink -Target $sourceDir | Out-Null
Write-Host "[XYTools] Linked successfully!" -ForegroundColor Green
Write-Host "  Link  : $targetLink"
Write-Host "  Target: $sourceDir"
Write-Host "  Tip   : Edit code here and type /reload in WoW to verify changes immediately." -ForegroundColor Cyan
