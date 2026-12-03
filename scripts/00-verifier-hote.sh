#!/usr/bin/env bash
# 00-verifier-hote.sh — contrôles préalables (ne modifie rien)
# En mode hôte : vérifie Debian 13, ports libres, pas de serveur concurrent.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
source ./config.env
R=$'\e[31m'; V=$'\e[32m'; J=$'\e[33m'; N=$'\e[0m'
ERR=0
ok()   { echo "  ${V}OK${N}  $*"; }
warn() { echo "  ${J}!!${N}  $*"; }
ko()   { echo "  ${R}KO${N}  $*"; ERR=1; }

echo "== Contrôles préalables =="
. /etc/os-release
if [[ "${ID:-}" == "debian" && "${VERSION_ID:-}" == "13" ]]; then ok "Debian 13 détecté"
else warn "Système ${PRETTY_NAME:-inconnu} : ce kit est prévu pour Debian 13 (PHP ${PHP_VERSION})"; fi

if [[ "$MODE_HOTE" == "oui" ]]; then
  ok "Mode hôte : hostname, réseau, fuseau, compte root et mises à jour auto ne seront pas modifiés"
  [[ -z "$NET_IFACE" ]] || ko "NET_IFACE doit être vide en mode hôte (sinon l'étape réseau serait lancée)"
fi

for port in 80 443 8089; do
  if ss -Htln "sport = :${port}" | grep -q .; then
    quel="$(ss -Htlnp "sport = :${port}" | head -1 | sed 's/.*users:/users:/')"
    # Nginx déjà installé par ce kit : acceptable (rejeu)
    if echo "$quel" | grep -q nginx; then warn "port ${port} déjà utilisé par nginx (rejeu ?)"
    else ko "port ${port} déjà utilisé : ${quel} — arrête ce service d'abord"; fi
  else ok "port ${port} libre"
  fi
done
if systemctl is-active --quiet apache2 2>/dev/null; then ko "Apache est actif : désactive-le (sudo systemctl disable --now apache2)"; fi
if dpkg -s mysql-server &>/dev/null || dpkg -s mysql-community-server &>/dev/null; then
  ko "MySQL est installé : il est en conflit avec MariaDB (le kit utilise MariaDB)"
fi
if ss -Htln "sport = :3306" | grep -q . && ! systemctl is-active --quiet mariadb 2>/dev/null; then
  ko "Le port 3306 est déjà pris par un autre serveur de base de données"
fi
ram=$(awk '/MemTotal/ {printf "%d", $2/1024}' /proc/meminfo)
(( ram >= 3500 )) && ok "RAM : ${ram} Mo" || warn "RAM : ${ram} Mo (recommandé : 4 Go) — baisse INNODB_POOL si besoin"
libre=$(df --output=avail -BG / | tail -1 | tr -dc '0-9')
(( libre >= 8 )) && ok "Espace libre sur / : ${libre} Go" || ko "Espace libre sur / : ${libre} Go (minimum 8 Go)"
getent hosts deb.debian.org >/dev/null && ok "Résolution DNS / accès apt" || warn "Pas d'accès à deb.debian.org : l'installation des paquets échouera"
[[ $ERR -eq 0 ]] || { echo; echo "${R}Corrige les points KO puis relance.${N}"; exit 1; }
