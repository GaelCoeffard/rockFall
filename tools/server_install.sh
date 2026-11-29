#!/usr/bin/env bash
# Installation / mise à jour du serveur RockFall sur le VPS (lancé par tools/deploy_server.ps1).
# Même organisation que VoltRiders : exécutable dans /opt/games/rockfall, dossier de travail
# /var/lib/games/rockfall, service systemd « rockfall » lancé par l'utilisateur godot-server, avec les
# mêmes protections. Port UDP 7780 (BlockFight 7777, HyperRoll 7778, VoltRiders 7779).
set -e
PORT=7780
DIR=/opt/games/rockfall
DATA=/var/lib/games/rockfall
USER_GROUP=godot-server
sudo install -d -o root -g $USER_GROUP -m 750 $DIR
sudo install -o root -g $USER_GROUP -m 750 /tmp/rockfall.x86_64 $DIR/rockfall.x86_64
rm -f /tmp/rockfall.x86_64
# Données du jeu : à côté de l'exécutable si l'export ne les a pas intégrées (« Embed PCK » décoché).
if [ -f /tmp/rockfall.pck ]; then
	sudo install -o root -g $USER_GROUP -m 640 /tmp/rockfall.pck $DIR/rockfall.pck
	rm -f /tmp/rockfall.pck
else
	sudo rm -f $DIR/rockfall.pck
fi
sudo install -d -o $USER_GROUP -g $USER_GROUP -m 700 $DATA
FIRST=0
[ -f /etc/systemd/system/rockfall.service ] || FIRST=1
# --headless -- --server : démarre en serveur même si l'export n'est pas en mode « serveur dédié ».
sudo tee /etc/systemd/system/rockfall.service > /dev/null <<UNIT
[Unit]
Description=RockFall Dedicated Server
Wants=network-online.target
After=network-online.target

[Service]
Type=simple

User=$USER_GROUP
Group=$USER_GROUP

WorkingDirectory=$DIR
Environment=HOME=$DATA

ExecStart=$DIR/rockfall.x86_64 --headless -- --server --port=$PORT

Restart=on-failure
RestartSec=5

NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=$DATA

PrivateDevices=true
ProtectClock=true
ProtectKernelTunables=true
ProtectKernelModules=true
ProtectKernelLogs=true
ProtectControlGroups=true
ProtectHostname=true
RestrictSUIDSGID=true
LockPersonality=true
UMask=0077

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
if [ $FIRST = 1 ]; then
	sudo systemctl enable rockfall
fi
if command -v ufw > /dev/null; then sudo ufw allow $PORT/udp > /dev/null; fi
sudo systemctl reset-failed rockfall 2> /dev/null || true
sudo systemctl restart rockfall
sleep 3
systemctl --no-pager status rockfall | head -n 5
sudo journalctl -u rockfall -n 8 --no-pager
