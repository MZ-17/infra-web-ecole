#!/usr/bin/env bash
# sonde.sh — vérifie services, sites et disque ; tente une auto-réparation.
# Lancé chaque minute par cron. Journal : /var/log/infra-sonde.log
# Les alertes ne sont envoyées qu'au changement d'état (pas de spam).
set -uo pipefail
# shellcheck disable=SC1091
source /etc/infra-web.env
LOG=/var/log/infra-sonde.log
ETAT_DIR=/var/lib/infra-sonde; mkdir -p "$ETAT_DIR"
horo() { date '+%F %T'; }

alerte() {   # alerte <clé> <ok|ko> <message>
  local cle="$1" etat="$2" msg="$3" precedent
  precedent="$(cat "$ETAT_DIR/$cle" 2>/dev/null || echo ok)"
  echo "$(horo) [$etat] $cle : $msg" >>"$LOG"
  if [[ "$etat" != "$precedent" ]]; then
    echo "$etat" >"$ETAT_DIR/$cle"
    local sujet="[${SHORT_HOSTNAME}] ${etat^^} ${cle}"
    echo -e "$(horo)\n${msg}" | mail -s "$sujet" "$ALERT_EMAIL" 2>/dev/null || true
    logger -t sonde "$sujet - $msg"
  fi
}

# 1) Services critiques : redémarrage automatique si arrêtés
for svc in nginx "php${PHP_VERSION}-fpm" mariadb fail2ban ssh; do
  if systemctl is-active --quiet "$svc"; then
    alerte "service-$svc" ok "actif"
  else
    systemctl restart "$svc" 2>>"$LOG"
    sleep 3
    if systemctl is-active --quiet "$svc"; then
      alerte "service-$svc" ko "était arrêté — redémarré automatiquement"
      echo ok >"$ETAT_DIR/service-$svc"   # réparé : on repasse à ok
    else
      alerte "service-$svc" ko "ARRÊTÉ et redémarrage impossible : $(journalctl -u "$svc" -n 3 --no-pager | tail -n 3 | tr '\n' ' ')"
    fi
  fi
done

# 2) Sites : code HTTP et temps de réponse
declare -A URLS=(
  [vitrine]="https://${SITE_VITRINE}/"
  [portail]="https://${SITE_PORTAIL}/sante.php"
)
for nom in "${!URLS[@]}"; do
  hote="${URLS[$nom]#https://}"; hote="${hote%%/*}"
  # --resolve : on interroge le serveur local quel que soit le DNS
  res="$(curl -s -o /dev/null -w '%{http_code} %{time_total}' --max-time 10 \
         --resolve "${hote}:443:127.0.0.1" "${URLS[$nom]}" 2>/dev/null)" || res="000 0"
  code="${res%% *}"; temps="${res##* }"
  if [[ "$code" =~ ^(200|301|302)$ ]]; then
    alerte "site-$nom" ok "HTTP $code en ${temps}s"
  else
    alerte "site-$nom" ko "HTTP $code (${URLS[$nom]})"
  fi
done

# 3a) Disques supplémentaires (ex. disque de démonstration S2) : alerte seulement
for mnt in ${DISK_EXTRA:-}; do
  mountpoint -q "$mnt" || continue
  u="$(df --output=pcent "$mnt" | tail -1 | tr -dc '0-9')"
  cle="disque-$(echo "$mnt" | tr '/' '_')"
  if (( u >= DISK_ALERT_PCT )); then alerte "$cle" ko "disque ${mnt} à ${u}% (seuil ${DISK_ALERT_PCT}%)"
  else alerte "$cle" ok "disque ${mnt} à ${u}%"; fi
done

# 3) Disque : alerte au-delà du seuil + nettoyage d'urgence au-delà de 95 %
usage="$(df --output=pcent / | tail -1 | tr -dc '0-9')"
if (( usage >= 95 )); then
  journalctl --vacuum-size=200M >/dev/null 2>&1
  apt-get clean
  find /var/log -name '*.gz' -mtime +7 -delete
  find /var/cache/nginx/fastcgi -type f -delete
  usage_apres="$(df --output=pcent / | tail -1 | tr -dc '0-9')"
  alerte disque ko "disque / à ${usage}% — nettoyage d'urgence effectué, maintenant ${usage_apres}%. Plus gros dossiers : $(du -xh / --max-depth=2 2>/dev/null | sort -rh | head -5 | tr '\n' ' ')"
elif (( usage >= DISK_ALERT_PCT )); then
  alerte disque ko "disque / à ${usage}% (seuil ${DISK_ALERT_PCT}%)"
else
  alerte disque ok "disque / à ${usage}%"
fi

# 4) Mémoire disponible
mem_dispo="$(awk '/MemAvailable/ {printf "%d", $2/1024}' /proc/meminfo)"
if (( mem_dispo < 200 )); then alerte memoire ko "seulement ${mem_dispo} Mo disponibles"
else alerte memoire ok "${mem_dispo} Mo disponibles"; fi

# 5) Certificats : expiration dans moins de 15 jours
for d in /etc/nginx/certs/*/; do
  site="$(basename "$d")"
  if ! openssl x509 -checkend $((15*86400)) -noout -in "${d}fullchain.pem" >/dev/null 2>&1; then
    alerte "cert-$site" ko "certificat de $site expire dans moins de 15 jours"
  else
    alerte "cert-$site" ok "certificat valide"
  fi
done

# Garder un journal raisonnable
tail -n 20000 "$LOG" >"$LOG.tmp" && mv "$LOG.tmp" "$LOG"
