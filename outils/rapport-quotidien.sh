#!/usr/bin/env bash
# rapport-quotidien.sh — synthèse des dernières 24 h envoyée par mail
set -uo pipefail
# shellcheck disable=SC1091
source /etc/infra-web.env
hier="$(date -d yesterday '+%d/%b/%Y')"
{
  echo "=== Rapport ${SHORT_HOSTNAME} — $(date '+%F %T') ==="
  echo; echo "--- Système ---"
  uptime
  df -h / /var | sed 1d
  free -h | sed -n 2p
  echo; echo "--- Trafic d'hier (requêtes par site) ---"
  for f in /var/log/nginx/*.access.log /var/log/nginx/*.access.log.1; do
    [[ -f "$f" ]] || continue
    printf '%-40s %s\n' "$(basename "$f")" "$(grep -c "$hier" "$f")"
  done
  echo; echo "--- Codes HTTP d'hier (tous sites) ---"
  cat /var/log/nginx/*.access.log* 2>/dev/null | grep "$hier" | awk '{print $9}' | sort | uniq -c | sort -rn | head
  echo; echo "--- Top 10 IP d'hier ---"
  cat /var/log/nginx/*.access.log* 2>/dev/null | grep "$hier" | awk '{print $1}' | sort | uniq -c | sort -rn | head
  echo; echo "--- Erreurs 5xx récentes ---"
  grep -h '" 5[0-9][0-9] ' /var/log/nginx/*.access.log 2>/dev/null | tail -5
  echo; echo "--- Fail2ban ---"
  for j in $(fail2ban-client status | sed -n 's/.*Jail list:\s*//p' | tr ',' ' '); do
    printf '%-18s bannis actuellement : %s\n' "$j" "$(fail2ban-client status "$j" | awk -F: '/Currently banned/ {gsub(/ /,"",$2); print $2}')"
  done
  echo; echo "--- Dernière sauvegarde ---"
  ls -lh "${BACKUP_DIR}"/daily 2>/dev/null | tail -3
  tail -3 /var/log/infra-backup.log 2>/dev/null
  echo; echo "--- Incidents de la sonde (24 h) ---"
  grep "^$(date -d yesterday +%F)\|^$(date +%F)" /var/log/infra-sonde.log 2>/dev/null | grep '\[ko\]' | tail -20
  echo; echo "--- Mises à jour en attente ---"
  apt list --upgradable 2>/dev/null | sed 1d | wc -l
  [[ -f /var/run/reboot-required ]] && echo "REDÉMARRAGE REQUIS"
} | mail -s "[${SHORT_HOSTNAME}] Rapport quotidien" "$ALERT_EMAIL"
