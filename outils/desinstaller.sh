#!/usr/bin/env bash
# desinstaller.sh — retire ce que le kit a ajouté à ta machine (mode hôte).
# Usage : sudo ./outils/desinstaller.sh              (config, sites, bases, cron, CA, hosts)
#         sudo ./outils/desinstaller.sh --paquets    (+ purge nginx, mariadb, php, fail2ban, netdata...)
set -uo pipefail
[[ $EUID -eq 0 ]] || { echo "Lance avec sudo."; exit 1; }
source /etc/infra-web.env 2>/dev/null || source "$(dirname "$0")/../config.env"
echo "Cela supprime les sites (/srv/www), les bases wp_vitrine et portail, les sauvegardes locales"
echo "(${BACKUP_DIR}), les tâches cron du kit, l'AC locale et les entrées /etc/hosts."
read -rp "Continuer ? (tape oui) " r; [[ "$r" == "oui" ]] || exit 1

systemctl stop nginx 2>/dev/null
rm -f /etc/cron.d/infra-supervision /etc/cron.d/infra-sauvegarde
# Disque de démo S2
mountpoint -q /srv/demo-disque && umount /srv/demo-disque
rm -rf /var/lib/infra-demo /srv/demo-disque
# Montages SFTP (bind)
for m in $(grep -oE '/srv/sftp/[^ ]+' /etc/fstab | sort -u); do mountpoint -q "$m" && umount "$m"; done
sed -i '\#/srv/sftp/#d' /etc/fstab
systemctl daemon-reload
rm -rf /srv/sftp /srv/www
# Bases et utilisateurs MariaDB
mariadb -e "DROP DATABASE IF EXISTS \`${DB_WP_NAME}\`; DROP DATABASE IF EXISTS \`${DB_PORTAIL_NAME}\`;
  DROP USER IF EXISTS '${DB_WP_USER}'@'localhost'; DROP USER IF EXISTS '${DB_PORTAIL_USER}'@'localhost';
  DROP USER IF EXISTS 'backup'@'localhost'; DROP USER IF EXISTS 'netdata'@'localhost';" 2>/dev/null
# Utilisateurs système du kit
for u in site-vitrine site-portail redacteur; do id "$u" &>/dev/null && userdel "$u"; done
# Nginx / PHP / SSH / Fail2ban : fichiers du kit
rm -f /etc/nginx/sites-enabled/{00-default,vitrine,portail,docs,supervision}.conf \
      /etc/nginx/sites-available/{00-default,vitrine,portail,docs,supervision}.conf \
      /etc/nginx/conf.d/stub-status.conf /etc/php/*/fpm/pool.d/site-*.conf /etc/php/*/fpm/conf.d/99-infra.ini \
      /etc/ssh/sshd_config.d/99-durcissement.conf /etc/fail2ban/jail.local \
      /etc/sysctl.d/99-infra-performance.conf /etc/logrotate.d/infra-web \
      /etc/mysql/mariadb.conf.d/60-infra.cnf
rm -rf /etc/nginx/certs /etc/nginx/htpasswd /var/cache/nginx/fastcgi
systemctl reload ssh 2>/dev/null; systemctl restart fail2ban 2>/dev/null
# AC locale et /etc/hosts
rm -f /usr/local/share/ca-certificates/ecole-ca.crt; update-ca-certificates --fresh >/dev/null
rm -rf /etc/ssl/ecole-ca
sed -i '/# infra-web-ecole$/d' /etc/hosts
# Règles pare-feu ajoutées par le kit
if command -v ufw >/dev/null; then
  ufw delete allow 80/tcp 2>/dev/null; ufw delete allow 443/tcp 2>/dev/null; ufw delete limit "${SSH_PORT}/tcp" 2>/dev/null
fi
rm -rf "${BACKUP_DIR}" /var/lib/infra-sonde /usr/local/sbin/{sonde,rapport-quotidien,sauvegarde,restauration,maj-wordpress}.sh /etc/infra-web.env
if [[ "${1:-}" == "--paquets" ]]; then
  DEBIAN_FRONTEND=noninteractive apt-get purge -y nginx 'nginx-*' mariadb-server mariadb-client 'php8*' php-imagick fail2ban netdata 'netdata-*' openssh-server
  apt-get autoremove -y
fi
echo "Terminé. Retire aussi ~/ecole-ca.crt et l'AC de tes navigateurs (Paramètres > Certificats)."
echo "Les secrets /root/.infra-secrets.env, /root/portail-comptes-demo.txt et /root/sftp-comptes.txt sont conservés : supprime-les si tu veux."
