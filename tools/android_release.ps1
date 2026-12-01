# Exporte l'APK de publication signé de RockFall (préréglage « Android »), et l'installe si un téléphone est branché.
# À lancer depuis le dossier du projet :
#   powershell -ExecutionPolicy Bypass -File tools\android_release.ps1 -Keystore C:\chemin\rockfall.keystore -Alias rockfall
# Le mot de passe du keystore n'est jamais écrit dans le projet : il est lu dans la variable d'environnement
# ROCKFALL_KEYSTORE_PASSWORD, sinon demandé au clavier. Godot le reçoit par ses variables
# GODOT_ANDROID_KEYSTORE_RELEASE_* (rien n'est enregistré dans export_presets.cfg).
#
# Créer un keystore (une seule fois, à conserver précieusement avec son mot de passe : sans lui, impossible de
# publier une mise à jour de l'application) :
#   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore rockfall.keystore `
#     -alias rockfall -keyalg RSA -keysize 2048 -validity 10000
#
# Options : -NoInstall pour ne pas installer sur le téléphone, -Debug pour un APK de débogage (keystore de debug).
param(
    [string]$Keystore = $env:ROCKFALL_KEYSTORE,
    [string]$Alias = $(if ($env:ROCKFALL_KEYSTORE_ALIAS) { $env:ROCKFALL_KEYSTORE_ALIAS } else { "rockfall" }),
    [switch]$NoInstall,
    [switch]$Debug
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$godot = "C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe"
$adb = Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"
$dir = Join-Path $root "output\android"
New-Item -ItemType Directory -Force $dir | Out-Null

$version = (Select-String -Path (Join-Path $root "project.godot") -Pattern '^config/version="(.*)"').Matches[0].Groups[1].Value
$code = (Select-String -Path (Join-Path $root "export_presets.cfg") -Pattern '^version/code=(\d+)').Matches[0].Groups[1].Value

if ($Debug) {
    $out = Join-Path $dir "RockFall-$version-debug.apk"
    Remove-Item $out -ErrorAction SilentlyContinue
    Write-Host "Export de débogage $version (code $code)..."
    & $godot --headless --path $root --export-debug "Android" $out | Out-Null
} else {
    if (-not $Keystore -or -not (Test-Path $Keystore)) {
        throw "Keystore introuvable : passe -Keystore <chemin> (ou la variable ROCKFALL_KEYSTORE). Voir l'en-tête du script pour en créer un."
    }
    $password = $env:ROCKFALL_KEYSTORE_PASSWORD
    if (-not $password) {
        $secure = Read-Host "Mot de passe du keystore" -AsSecureString
        $password = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
    }
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = (Resolve-Path $Keystore).Path
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $Alias
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $password
    $out = Join-Path $dir "RockFall-$version.apk"
    Remove-Item $out -ErrorAction SilentlyContinue
    Write-Host "Export de publication $version (code $code), signé avec l'alias « $Alias »..."
    try {
        & $godot --headless --path $root --export-release "Android" $out | Out-Null
    } finally {
        Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -ErrorAction SilentlyContinue
    }
}
if (-not (Test-Path $out)) { throw "Export raté : $out introuvable (lancer Godot sans --headless pour voir l'erreur)" }
Write-Host ("APK : {0} ({1:N1} Mo)" -f $out, ((Get-Item $out).Length / 1MB))

# Vérification de la signature (apksigner du SDK Android, s'il est là).
$apksigner = Get-ChildItem (Join-Path $env:LOCALAPPDATA "Android\Sdk\build-tools") -Recurse -Filter apksigner.bat -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending | Select-Object -First 1
if ($apksigner) {
    & $apksigner.FullName verify --print-certs $out | Select-String "Signer #1 certificate DN"
}

if (-not $NoInstall -and (Test-Path $adb)) {
    $devices = & $adb devices | Select-String "\tdevice$"
    foreach ($d in $devices) {
        $serial = ($d.Line -split "\t")[0]
        Write-Host "Installation sur $serial..."
        $result = & $adb -s $serial install -r $out 2>&1 | Out-String
        Write-Host $result.Trim()
        if ($result -match "INSTALL_FAILED_UPDATE_INCOMPATIBLE|signatures do not match") {
            Write-Host "La version installée est signée par une autre clé (APK de débogage ?)."
            Write-Host "Désinstalle RockFall du téléphone (ses réglages seront perdus), puis relance le script :"
            Write-Host "  & `"$adb`" -s $serial uninstall com.coeffard.rockfall"
        }
    }
    if (-not $devices) { Write-Host "Aucun téléphone branché (adb) : APK non installé." }
}
