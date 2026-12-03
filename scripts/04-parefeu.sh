#!/usr/bin/env bash
# 04-parefeu.sh — UFW : entrant fermé sauf 22 (limité), 80, 443
#   Mode hôte : on AJOUTE nos règles sans "reset" des règles que tu aurais déjà.
#               PARE_FEU="non" dans config.env pour ne pas toucher au pare-feu.
source "$(dirname "$0")/lib.sh"
require_root

if [[ "$MODE_HOTE" == "oui" && "$PARE_FEU" != "oui" ]]; then
  warn "PARE_FEU=non : pare-feu non modifié."
  exit 0
fi

apt_install ufw
if [[ "$MODE_HOTE" != "oui" ]]; then
  ufw --force reset >/dev/null
fi
ufw default deny incoming
ufw default allow outgoing
ufw logging medium

# 'limit' = refuse une IP qui ouvre plus de 6 connexions en 30 s
ufw limit "${SSH_PORT}/tcp" comment 'SSH admin'
ufw allow 80/tcp  comment 'HTTP (redirection vers HTTPS + ACME)'
ufw allow 443/tcp comment 'HTTPS'

ufw --force enable
ufw status verbose | tee -a "$LOG_FILE"
log "04-parefeu : OK (entrant : ${SSH_PORT}, 80, 443 ; le trafic local 127.0.0.1 n'est jamais bloqué)"
