<#
.SYNOPSIS
    Attend que les APKs d'une GitHub Release soient publiés (Time-Lock inclus) SANS utiliser `gh`,
    les télécharge automatiquement via curl.exe/HTTPS, et (optionnellement) les installe via ADB
    en respectant la politique Zéro-Trace.

.EXAMPLE
    .\wait_and_download_release.ps1 -Repo "joshdeutc/custos-ultimus" -Tag "v1.18"
    .\wait_and_download_release.ps1 -Repo "joshdeutc/custos-ultimus" -Tag "v1.18" -Install -Device "qc4dbuv8emzh6575"
    .\wait_and_download_release.ps1 -Repo "joshdeutc/custos" -Tag "latest" -Assets @("guardian-release.apk") -Install
#>

param(
    [string]$Repo = "joshdeutc/custos",
    [string]$Tag = "latest",
    [string[]]$Assets = @("guardian-release.apk", "app-me-release.apk"),
    [int]$PollSeconds = 60,
    [int]$TimeoutMinutes = 240,
    [switch]$Install,
    [string]$Device = "",
    [switch]$Force,
    [switch]$KeepApks
)

$ErrorActionPreference = "Stop"

function Get-AssetUrl {
    param([string]$RepoName, [string]$ReleaseTag, [string]$AssetName)
    if ($ReleaseTag -eq "latest") {
        return "https://github.com/$RepoName/releases/latest/download/$AssetName"
    }
    $cleanTag = if ($ReleaseTag.StartsWith("v")) { $ReleaseTag } else { "v$ReleaseTag" }
    return "https://github.com/$RepoName/releases/download/$cleanTag/$AssetName"
}

function Test-UrlReady {
    param([string]$Url)
    # HEAD avec suivi des redirections (-L) et échec sur HTTP >= 400 (-f)
    & curl.exe -f -s -I -L --max-time 20 $Url 2>$null | Out-Null
    return ($LASTEXITCODE -eq 0)
}

$deadline = (Get-Date).AddMinutes($TimeoutMinutes)
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "  WAIT & DOWNLOAD RELEASE (SANS gh / HTTPS direct)" -ForegroundColor Cyan
Write-Host "  Repo: $Repo | Tag: $Tag" -ForegroundColor Cyan
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "  Assets: $($Assets -join ', ')" -ForegroundColor Gray
Write-Host "  Polling toutes les ${PollSeconds}s (timeout: ${TimeoutMinutes} min)" -ForegroundColor Gray

$allReady = $false
while ((Get-Date) -lt $deadline) {
    $ts = Get-Date -Format "HH:mm:ss"
    $missing = @()
    foreach ($asset in $Assets) {
        $url = Get-AssetUrl -RepoName $Repo -ReleaseTag $Tag -AssetName $asset
        if (-not (Test-UrlReady -Url $url)) {
            $missing += $asset
        }
    }

    if ($missing.Count -eq 0) {
        Write-Host "[$ts] [OK] Tous les APKs sont disponibles sur GitHub Release !" -ForegroundColor Green
        $allReady = $true
        break
    }

    Write-Host "[$ts] En attente de publication ($($missing -join ', '))... nouvel essai dans ${PollSeconds}s" -ForegroundColor White
    Start-Sleep -Seconds $PollSeconds
}

if (-not $allReady) {
    throw "Timeout atteint (${TimeoutMinutes} min) : release $Repo ($Tag) non disponible."
}

$tempDir = Join-Path $PSScriptRoot "temp_release_download"
if (Test-Path $tempDir) { Remove-Item -Path $tempDir -Recurse -Force }
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

try {
    Write-Host "`n[1/2] Téléchargement des APKs depuis GitHub Release..." -ForegroundColor Yellow
    $downloaded = @()
    foreach ($asset in $Assets) {
        $url = Get-AssetUrl -RepoName $Repo -ReleaseTag $Tag -AssetName $asset
        $outPath = Join-Path $tempDir $asset
        Write-Host "  Téléchargement de $asset..." -ForegroundColor Gray
        & curl.exe -f -s -L -o $outPath $url
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $outPath) -or ((Get-Item $outPath).Length -lt 100000)) {
            throw "Échec du téléchargement de $asset ($url)."
        }
        $sizeMb = [math]::Round((Get-Item $outPath).Length / 1MB, 2)
        Write-Host "  [OK] $asset ($sizeMb Mo)" -ForegroundColor Green
        $downloaded += $outPath
    }

    if ($Install) {
        Write-Host "`n[2/2] Installation via ADB..." -ForegroundColor Yellow
        $adb = if (Get-Command adb -ErrorAction SilentlyContinue) { "adb" }
               elseif (Test-Path "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe") { "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" }
               else { throw "ADB introuvable." }

        # Éviter que PowerShell 5.1 traite "* daemon not running" (stderr) comme une erreur fatale
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        & $adb start-server 2>&1 | Out-Null
        $ErrorActionPreference = $prevEap

        $targetDevice = $Device
        if (-not $targetDevice) {
            $prevEap = $ErrorActionPreference
            $ErrorActionPreference = "Continue"
            $devOut = & $adb devices 2>&1 | Out-String
            $ErrorActionPreference = $prevEap
            if ($devOut -match "(\S+)\s+device\b") {
                $targetDevice = $matches[1]
            } else {
                throw "Aucun appareil ADB autorisé détecté. Précisez -Device <ip:port ou serial>."
            }
        } elseif ($targetDevice -match ":") {
            $prevEap = $ErrorActionPreference
            $ErrorActionPreference = "Continue"
            & $adb connect $targetDevice 2>&1 | Out-Null
            $ErrorActionPreference = $prevEap
        }

        Write-Host "  Appareil cible : $targetDevice" -ForegroundColor Gray

        # Garde-fou anti-erreur de téléphone (Supremus vs Ultimus)
        if (-not $Force) {
            $prevEap = $ErrorActionPreference
            $ErrorActionPreference = "Continue"
            $installedPkgs = & $adb -s $targetDevice shell "pm list packages" 2>&1 | Out-String
            $ErrorActionPreference = $prevEap
            if ($Repo -match "custos-ultimus") {
                if ($installedPkgs -notmatch "com\.jo\.custos\.ultimus\.") {
                    throw "SÉCURITÉ : '$targetDevice' ne contient pas Custos Ultimus (com.jo.custos.ultimus.*). Vérifiez le téléphone cible (ou ajoutez -Force pour une première installation)."
                }
            } elseif ($Repo -match "/custos$") {
                if ($installedPkgs -notmatch "com\.jo\.custos\.guardian" -and $installedPkgs -notmatch "com\.jo\.selfcontrol\.ultimate") {
                    throw "SÉCURITÉ : '$targetDevice' ne contient pas Custos Supremus (com.jo.custos.guardian / com.jo.selfcontrol.ultimate). Vérifiez le téléphone cible (ou ajoutez -Force pour une première installation)."
                }
            }
        }

        foreach ($apkPath in $downloaded) {
            $name = Split-Path -Leaf $apkPath
            Write-Host "  Installation de $name..." -ForegroundColor Gray
            $res = & $adb -s $targetDevice install -r $apkPath 2>&1 | Out-String
            if ($res -notmatch "Success") {
                throw "Échec installation de $name :`n$res"
            }
            Write-Host "  [OK] $name installé (Success)" -ForegroundColor Green
        }
    } else {
        Write-Host "`n[2/2] APKs prêts dans : $tempDir" -ForegroundColor Cyan
        Write-Host "  (Pensez à les supprimer après installation — Politique Zéro-Trace.)" -ForegroundColor Gray
    }
} finally {
    if ($Install -and -not $KeepApks -and (Test-Path $tempDir)) {
        Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "`n[Zéro-Trace] Dossier temporaire purgé : $tempDir" -ForegroundColor Gray
    }
}
