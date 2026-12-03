#!/usr/bin/env bash
# 12-sauvegardes.sh — installe sauvegarde/restauration + planification cron
source "$(dirname "$0")/lib.sh"
require_root

install -m 750 "${KIT_DIR}/outils/sauvegarde.sh"   /usr/local/sbin/sauvegarde.sh
install -m 750 "${KIT_DIR}/outils/restauration.sh" /usr/local/sbin/restauration.sh
install -m 750 "${KIT_DIR}/outils/maj-wordpress.sh" /usr/local/sbin/maj-wordpress.sh
install -m 640 "${KIT_DIR}/config.env" /etc/infra-web.env
echo "ADMIN_USER=\"${ADMIN_USER}\"" >>/etc/infra-web.env     # SUDO_USER n'existe pas dans cron
install -d -m 700 "$BACKUP_DIR"

if [[ -n "$BACKUP_REMOTE" && ! -f /root/.ssh/backup_ed25519 ]]; then
  ssh-keygen -t ed25519 -N '' -C "backup@${SHORT_HOSTNAME}" -f /root/.ssh/backup_ed25519 >/dev/null
  warn "Ajoute cette clé dans authorized_keys du serveur de sauvegarde :"
  cat /root/.ssh/backup_ed25519.pub
fi

cat >/etc/cron.d/infra-sauvegarde <<'EOF'
# Sauvegarde complète chaque nuit à 02h30
30 2 * * * root /usr/local/sbin/sauvegarde.sh >/dev/null 2>&1
# Test d'intégrité de la dernière sauvegarde chaque lundi à 06h00
0 6 * * 1 root /usr/local/sbin/restauration.sh verifier >>/var/log/infra-backup.log 2>&1
EOF
chmod 644 /etc/cron.d/infra-sauvegarde

if [[ "$MODE_HOTE" == "oui" ]]; then
  warn "PC personnel : le cron (sauvegarde 02h30, rapport 07h15) ne s'exécute que si la machine est allumée."
fi
log "Première sauvegarde"
/usr/local/sbin/sauvegarde.sh
/usr/local/sbin/restauration.sh verifier
log "12-sauvegardes : OK (sauvegardes dans ${BACKUP_DIR})"
