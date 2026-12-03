#!/usr/bin/env bash
# 10-securite.sh — Fail2ban (SSH, Nginx, WordPress, portail), durcissement noyau
#   Mode hôte : pas de verrouillage du compte root, sysctl limité aux réglages de performance.
source "$(dirname "$0")/lib.sh"
require_root

apt_install fail2ban python3-systemd
cp "${KIT_DIR}"/configs/fail2ban/jail.local /etc/fail2ban/jail.local
cp "${KIT_DIR}"/configs/fail2ban/filter.d/*.conf /etc/fail2ban/filter.d/
sed -i "s/{{SSH_PORT}}/${SSH_PORT}/g; s/{{ALERT_EMAIL}}/${ALERT_EMAIL}/g" /etc/fail2ban/jail.local
if [[ "$MODE_HOTE" == "oui" ]]; then
  # UFW accepte tout le trafic de l'interface "lo" avant ses règles : un bannissement UFW n'aurait
  # aucun effet sur la démo en local. nftables (priorité plus haute) bloque bien.
  apt_install nftables
  sed -i 's/^banaction = ufw/banaction = nftables\nbanaction_allports = nftables[type=allports]/' /etc/fail2ban/jail.local
fi
fail2ban-client -t >/dev/null
systemctl enable fail2ban
systemctl restart fail2ban
sleep 2
fail2ban-client status | tee -a "$LOG_FILE"

if [[ "$MODE_HOTE" == "oui" ]]; then
  log "Réglages noyau (performance seulement : on ne touche pas au reste sur ton PC)"
  cp "${KIT_DIR}/configs/sysctl/99-performance.conf" /etc/sysctl.d/99-infra-performance.conf
else
  log "Durcissement noyau (sysctl)"
  cp "${KIT_DIR}/configs/sysctl/99-durcissement.conf" /etc/sysctl.d/99-durcissement.conf
fi
sysctl --system >/dev/null

if [[ "$MODE_HOTE" != "oui" ]]; then
  log "Verrouillage du compte root (connexion directe impossible, sudo uniquement)"
  passwd -l root >/dev/null
  apt_install needrestart
fi

log "Rotation des journaux applicatifs"
cp "${KIT_DIR}/configs/logrotate/infra-web" /etc/logrotate.d/infra-web
apt_install debsums
log "10-securite : OK"
