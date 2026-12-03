#!/usr/bin/env bash
# sauvegarde.sh — sauvegarde complète : sites, bases, configurations
#   Rotation : 14 quotidiennes, 8 hebdomadaires (dimanche), 6 mensuelles (le 1er)
#   Copie hors serveur via rsync/SSH si BACKUP_REMOTE est défini (règle 3-2-1)
# Usage : sauvegarde.sh            (lancé par cron à 02h30)
set -Eeuo pipefail
# shellcheck disable=SC1091
source /etc/infra-web.env
LOG=/var/log/infra-backup.log
DATE="$(date +%F_%H%M)"
TMP="${BACKUP_DIR}/.en-cours-${DATE}"
exec > >(tee -a "$LOG") 2>&1
echo "===== $(date '+%F %T') début sauvegarde ${DATE} ====="
trap 'echo "ÉCHEC ligne $LINENO"; rm -rf "$TMP"; echo "Échec sauvegarde ${DATE}" | mail -s "[${SHORT_HOSTNAME}] ÉCHEC sauvegarde" "$ALERT_EMAIL" 2>/dev/null; exit 1' ERR

umask 077
mkdir -p "$TMP" "${BACKUP_DIR}"/{daily,weekly,monthly}

# 1) Bases de données : dump cohérent sans bloquer les sites (--single-transaction)
for db in $(mariadb -N -e "SHOW DATABASES" | grep -Ev '^(information_schema|performance_schema|mysql|sys)$'); do
  echo "  base ${db}"
  mariadb-dump --single-transaction --quick --routines --triggers --events \
               --default-character-set=utf8mb4 "$db" | gzip -6 >"${TMP}/db-${db}.sql.gz"
done

# 2) Fichiers des sites (code + uploads + documents)
for site in /srv/www/*/; do
  nom="$(basename "$site")"
  echo "  site ${nom}"
  tar --acls --xattrs --exclude="${nom}/public/wp-content/cache" \
      -czf "${TMP}/site-${nom}.tar.gz" -C /srv/www "$nom"
done

# 3) Configuration du serveur (pour reconstruire une machine)
echo "  configuration"
tar --acls -czf "${TMP}/config-serveur.tar.gz" \
    /etc/nginx /etc/php /etc/mysql /etc/ssh/sshd_config.d /etc/fail2ban \
    /etc/netdata /etc/cron.d /etc/ufw /etc/infra-web.env \
    /etc/letsencrypt /etc/ssl/ecole-ca /root/.infra-secrets.env 2>/dev/null || true

# 4) Empreintes pour vérifier l'intégrité à la restauration
( cd "$TMP" && sha256sum ./* >SHA256SUMS )

# 5) Rangement + rotation
DEST="${BACKUP_DIR}/daily/${DATE}"
mv "$TMP" "$DEST"
if [[ "$(date +%u)" == "7" ]];  then cp -al "$DEST" "${BACKUP_DIR}/weekly/${DATE}"; fi
if [[ "$(date +%d)" == "01" ]]; then cp -al "$DEST" "${BACKUP_DIR}/monthly/${DATE}"; fi
purger() { find "$1" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' | sort -rn | tail -n +"$(( $2 + 1 ))" | cut -d' ' -f2- | xargs -r rm -rf; }
purger "${BACKUP_DIR}/daily"   "$BACKUP_RETENTION_DAYS"
purger "${BACKUP_DIR}/weekly"  8
purger "${BACKUP_DIR}/monthly" 6

# 6) Copie hors serveur
if [[ -n "${BACKUP_REMOTE:-}" ]]; then
  echo "  copie distante vers ${BACKUP_REMOTE}"
  rsync -a --delete -e "ssh -i /root/.ssh/backup_ed25519 -o BatchMode=yes" \
        "${BACKUP_DIR}/" "${BACKUP_REMOTE}/"
fi

echo "  taille : $(du -sh "$DEST" | cut -f1) — espace libre : $(df -h "$BACKUP_DIR" | awk 'NR==2{print $4}')"
echo "===== $(date '+%F %T') sauvegarde ${DATE} OK ====="
