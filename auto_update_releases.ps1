<#
.SYNOPSIS
    Routine légère (1 passage, sans `gh`, sans boucle) qui vérifie si de nouvelles releases GitHub
    sont publiées pour Custos Supremus, Custos Ultimus, Custos Studio et WebViews.
    - Ignore tout appareil non connecté.
    - Compare la `versionName` installée sur le téléphone avec le dernier tag GitHub avant tout téléchargement.
    - Délègue le téléchargement/installation/purge Zéro-Trace au `wait_and_download_release.ps1` de chaque dépôt.
#>

param(
    [switch]$DryRun
)

$ErrorActionPreference = "Continue"
$root = "c:\Users\jo\Documents\Personnal_project"
$logFile = Join-Path $PSScriptRoot "auto_update_releases.log"
$stateFile = Join-Path $PSScriptRoot ".release_updater_state.json"

$state = @{}
if (Test-Path $stateFile) {
    try {
        $jsonObj = Get-Content $stateFile -Raw | ConvertFrom-Json
        foreach ($prop in $jsonObj.PSObject.Properties) {
            $state[$prop.Name] = [string]$prop.Value
        }
    } catch {
        $state = @{}
    }
}

function Save-State {
    try {
        $state | ConvertTo-Json -Depth 3 | Set-Content -Path $stateFile -Encoding UTF8
    } catch {}
}

function Write-Log {
    param([string]$Msg)
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Msg"
    Write-Host $line
    Add-Content -Path $logFile -Value $line -ErrorAction SilentlyContinue
}

# Garder le log compact (<= 300 lignes)
if ((Test-Path $logFile) -and (Get-Content $logFile -ErrorAction SilentlyContinue).Count -gt 300) {
    $tail = Get-Content $logFile -Tail 150
    Set-Content -Path $logFile -Value $tail
}

function Get-LatestReleaseTag {
    param([string]$Repo)
    $redirect = & curl.exe -s -o NUL -w "%{redirect_url}" -I --max-time 10 "https://github.com/$Repo/releases/latest" 2>$null
    if ($LASTEXITCODE -eq 0 -and $redirect -match "/releases/tag/([^/\s?#]+)") {
        return $matches[1].Trim()
    }
    return $null
}

function Normalize-Version {
    param([string]$V)
    if (-not $V) { return "" }
    return ($V.Trim() -replace "^[vV]", "")
}

function Get-InstalledVersion {
    param([string]$Adb, [string]$Device, [string]$PackageName)
    $out = & $Adb -s $Device shell "dumpsys package $PackageName" 2>&1 | Out-String
    if ($out -match "versionName=([^\s\r\n]+)") {
        return $matches[1].Trim()
    }
    return $null
}

$adb = if (Get-Command adb -ErrorAction SilentlyContinue) { "adb" }
       elseif (Test-Path "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe") { "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" }
       else { Write-Log "ADB introuvable — arrêt."; exit 0 }

# Tenter discrètement de joindre le Pixel via Tailscale s'il n'est pas déjà listé
& $adb start-server 2>&1 | Out-Null
& $adb connect "100.104.70.72:5555" 2>&1 | Out-Null

$devLines = & $adb devices 2>&1 | Select-String "\s+device$"
$connectedDevices = @()
foreach ($dl in $devLines) {
    $serial = ($dl.Line -split "\s+")[0].Trim()
    if ($serial) { $connectedDevices += $serial }
}

if ($connectedDevices.Count -eq 0) {
    Write-Log "Aucun téléphone ADB connecté — rien à faire."
    exit 0
}

# Dédupliquer le Pixel si vu à la fois en USB et en Tailscale (priorité USB si présent)
$pixelUsb = $connectedDevices | Where-Object { $_ -eq "41111JEKB22083" }
$pixelTs = $connectedDevices | Where-Object { $_ -eq "100.104.70.72:5555" }
if ($pixelUsb -and $pixelTs) {
    $connectedDevices = $connectedDevices | Where-Object { $_ -ne "100.104.70.72:5555" }
}

# Cache des derniers tags GitHub (1 requête HEAD par dépôt et par passage)
$tagCache = @{}
function Get-CachedTag {
    param([string]$Repo)
    if (-not $tagCache.ContainsKey($Repo)) {
        $tagCache[$Repo] = Get-LatestReleaseTag -Repo $Repo
    }
    return $tagCache[$Repo]
}

$targets = @(
    @{
        Name    = "Custos Supremus"
        Repo    = "joshdeutc/custos"
        Script  = Join-Path $root "custos\wait_and_download_release.ps1"
        CheckPkg = "com.jo.custos.guardian"
        Assets  = @("guardian-release.apk", "app-me-release.apk")
    },
    @{
        Name    = "Custos Ultimus"
        Repo    = "joshdeutc/custos-ultimus"
        Script  = Join-Path $root "custos-ultimus\wait_and_download_release.ps1"
        CheckPkg = "com.jo.custos.ultimus.guardian"
        Assets  = @("guardian-release.apk", "app-me-release.apk")
    },
    @{
        Name    = "Custos Studio"
        Repo    = "joshdeutc/custos-studio"
        Script  = Join-Path $root "custos-studio\wait_and_download_release.ps1"
        CheckPkg = "com.custos.studio.app"
        Assets  = @("app-basic-release.apk")
    },
    @{
        Name    = "WebViews (Cinéma + MonLycée)"
        Repo    = "joshdeutc/webview_project"
        Script  = Join-Path $root "webview_project - Dev\wait_and_download_release.ps1"
        CheckPkg = "com.jo.tapology"
        Assets  = @("cinema-release.apk", "monlycee-release.apk")
    }
)

foreach ($device in $connectedDevices) {
    $pkgs = & $adb -s $device shell "pm list packages" 2>&1 | Out-String
    foreach ($t in $targets) {
        if ($pkgs -notmatch [regex]::Escape("package:$($t.CheckPkg)")) {
            continue
        }

        $latestTag = Get-CachedTag -Repo $t.Repo
        if (-not $latestTag) {
            Write-Log "[$device] $($t.Name) : impossible de lire le dernier tag de $($t.Repo) (ignoré)."
            continue
        }

        $installedVer = Get-InstalledVersion -Adb $adb -Device $device -PackageName $t.CheckPkg
        $normLatest = Normalize-Version $latestTag
        $normInstalled = Normalize-Version $installedVer
        $stateKey = "$device|$($t.Repo)"
        $lastInstalledTag = if ($state.ContainsKey($stateKey)) { $state[$stateKey] } else { "" }

        if ($normInstalled -and $normInstalled -eq $normLatest) {
            $state[$stateKey] = $latestTag
            Save-State
            Write-Log "[$device] $($t.Name) déjà à jour ($installedVer == $latestTag) — skip."
            continue
        }
        if ($lastInstalledTag -and $lastInstalledTag -eq $latestTag) {
            Write-Log "[$device] $($t.Name) tag $latestTag déjà installé (state) — skip."
            continue
        }

        if ($DryRun) {
            Write-Log "[$device] [DRY-RUN] $($t.Name) mise à jour détectée : $installedVer -> $latestTag (lastTag='$lastInstalledTag')"
            continue
        }

        Write-Log "[$device] $($t.Name) mise à jour détectée ($installedVer -> $latestTag) — lancement installation..."
        & $t.Script -Repo $t.Repo -Tag $latestTag -Assets $t.Assets -PollSeconds 10 -TimeoutMinutes 5 -Install -Device $device
        if ($LASTEXITCODE -eq 0) {
            $state[$stateKey] = $latestTag
            Save-State
            Write-Log "[$device] [OK] $($t.Name) mis à jour vers $latestTag."
        } else {
            Write-Log "[$device] [ERREUR] Échec mise à jour $($t.Name) ($latestTag)."
        }
    }
}
