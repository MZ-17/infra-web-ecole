#!/usr/bin/env bash
# restauration.sh — restaure un site et/ou une base depuis une sauvegarde
# Usage :
#   restauration.sh liste                         # sauvegardes disponibles
#   restauration.sh site <nom> [sauvegarde]       # ex: site vitrine  (défaut : la plus récente)
#   restauration.sh base <nom> [sauvegarde]       # ex: base wp_vitrine
#   restauration.sh complet <site> <base> [sauvegarde]
#   restauration.sh verifier [sauvegarde]         # test d'intégrité sans rien toucher
set -Eeuo pipefail
# shellcheck disable=SC1091
source /etc/infra-web.env
LOG=/var/log/infra-backup.log

derniere() { ls -1dt "${BACKUP_DIR}"/daily/* 2>/dev/null | head -1; }
choisir() {
  local s="${1:-}"
  if [[ -z "$s" ]]; then derniere
  elif [[ -d "$s" ]]; then echo "$s"
  else ls -1d "${BACKUP_DIR}"/{daily,weekly,monthly}/"$s" 2>/dev/null | head -1; fi
}
verifier() {
  local src="$1"
  ( cd "$src" && sha256sum -c --quiet SHA256SUMS ) || { echo "Intégrité KO pour $src" >&2; exit 1; }
  echo "Intégrité OK : $src"
}

restaurer_site() {
  local nom="$1" src="$2"
  local archive="${src}/site-${nom}.tar.gz"
  [[ -f "$archive" ]] || { echo "Pas d'archive site-${nom} dans $src" >&2; exit 1; }
  if [[ -d "/srv/www/${nom}" ]]; then
    local quarantaine
    quarantaine="/srv/www/.avant-restauration-${nom}-$(date +%s)"
    mv "/srv/www/${nom}" "$quarantaine"          # on garde l'état actuel au cas où
    echo "Ancien contenu déplacé dans ${quarantaine}"
  fi
  tar --acls --xattrs -xzf "$archive" -C /srv/www
  echo "$(date '+%F %T') site ${nom} restauré depuis ${src}" | tee -a "$LOG"
}

restaurer_base() {
  local db="$1" src="$2"
  local dump="${src}/db-${db}.sql.gz"
  [[ -f "$dump" ]] || { echo "Pas de dump db-${db} dans $src" >&2; exit 1; }
  # Copie de sécurité de l'état actuel avant écrasement
  mariadb-dump --single-transaction "$db" 2>/dev/null | gzip >"/root/avant-restauration-${db}-$(date +%s).sql.gz" || true
  mariadb -e "CREATE DATABASE IF NOT EXISTS \`${db}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
  gunzip -c "$dump" | mariadb "$db"
  echo "$(date '+%F %T') base ${db} restaurée depuis ${src}" | tee -a "$LOG"
}

action="${1:-}"; shift || true
case "$action" in
  liste)
    for t in daily weekly monthly; do
      echo "== $t =="; ls -1t "${BACKUP_DIR}/$t" 2>/dev/null | head -20; done ;;
  verifier)
    verifier "$(choisir "${1:-}")" ;;
  site)
    src="$(choisir "${2:-}")"; verifier "$src"; restaurer_site "$1" "$src"
    systemctl reload nginx ;;
  base)
    src="$(choisir "${2:-}")"; verifier "$src"; restaurer_base "$1" "$src" ;;
  complet)
    src="$(choisir "${3:-}")"; verifier "$src"; restaurer_site "$1" "$src"; restaurer_base "$2" "$src"
    systemctl reload nginx ;;
  *) sed -n '2,8p' "$0"; exit 1 ;;
esac
