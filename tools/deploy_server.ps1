# Exporte le serveur dédié RockFall (préréglage « Linux ») et l'installe sur le VPS OVH.
# À lancer depuis le dossier du projet :  powershell -ExecutionPolicy Bypass -File tools\deploy_server.ps1
# Utilise l'hôte SSH « OVH-Godot » de ~/.ssh/config (le même VPS que BlockFight, HyperRoll et VoltRiders).
# La phrase de passe de la clé SSH est demandée deux fois (copie, puis installation).
# Marche que le .pck soit intégré à l'exécutable (« Embed PCK ») ou à côté (rockfall.pck).
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$godot = "C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe"
$dir = Join-Path $root "output\server"
$out = Join-Path $dir "rockfall.x86_64"
$pck = Join-Path $dir "rockfall.pck"
New-Item -ItemType Directory -Force $dir | Out-Null
# Anciens fichiers supprimés : un vieux .pck ne doit pas partir avec le nouvel exécutable.
Remove-Item $out, $pck -ErrorAction SilentlyContinue

Write-Host "Export du serveur..."
& $godot --headless --path $root --export-release "Linux" $out | Out-Null
if (-not (Test-Path $out)) { throw "Export raté : $out introuvable" }
$files = @($out)
if (Test-Path $pck) { $files += $pck }

Write-Host "Copie sur le VPS..."
scp @files (Join-Path $root "tools\server_install.sh") OVH-Godot:/tmp/
if ($LASTEXITCODE -ne 0) { throw "Copie ratée" }

Write-Host "Installation et redémarrage du service..."
ssh -t OVH-Godot "sed -i 's/\r$//' /tmp/server_install.sh && bash /tmp/server_install.sh"
