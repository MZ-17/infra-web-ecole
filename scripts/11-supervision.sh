#!/usr/bin/env bash
# 11-supervision.sh — Netdata (métriques temps réel) + sonde maison toutes les minutes
source "$(dirname "$0")/lib.sh"
require_root

log "Installation de Netdata"
if apt-cache policy netdata 2>/dev/null | grep -q 'Candidate: [0-9]'; then
  apt_install netdata
else
  warn "Paquet netdata absent des dépôts Debian : installation via le script officiel (kickstart)"
  curl -fsSL https://get.netdata.cloud/kickstart.sh -o /tmp/netdata-kickstart.sh
  sh /tmp/netdata-kickstart.sh --non-interactive --stable-channel --disable-telemetry --dont-start-it >>"$LOG_FILE" 2>&1 \
    || die "Installation de Netdata impossible (voir ${LOG_FILE})"
  rm -f /tmp/netdata-kickstart.sh
fi
mkdir -p /etc/netdata && touch /etc/netdata/.opt-out-from-anonymous-statistics
# Netdata écoute uniquement en local ; l'accès passe par le proxy inverse HTTPS
# ([web] bind to = syntaxe actuelle ; [global] bind socket to IP = ancienne syntaxe, ignorée si inconnue)
if ! grep -q '^\[web\]' /etc/netdata/netdata.conf 2>/dev/null; then
  printf '\n[web]\n    bind to = 127.0.0.1\n' >>/etc/netdata/netdata.conf
else
  sed -i '/^\[web\]/a\    bind to = 127.0.0.1' /etc/netdata/netdata.conf
fi

# Collecteurs : Nginx (stub_status), PHP-FPM (status des pools), MariaDB
mkdir -p /etc/netdata/go.d
cat >/etc/netdata/go.d/nginx.conf <<'EOF'
jobs:
  - name: local
    url: http://127.0.0.1:8089/nginx_status
EOF
cat >/etc/netdata/go.d/phpfpm.conf <<'EOF'
jobs:
  - name: portail
    url: http://127.0.0.1:8089/fpm-status-portail?full&json
  - name: vitrine
    url: http://127.0.0.1:8089/fpm-status-vitrine?full&json
EOF
mariadb -e "CREATE USER IF NOT EXISTS 'netdata'@'localhost' IDENTIFIED VIA unix_socket;
            GRANT USAGE, REPLICATION CLIENT, PROCESS ON *.* TO 'netdata'@'localhost'; FLUSH PRIVILEGES;"
systemctl enable netdata
systemctl restart netdata

log "Proxy inverse HTTPS vers Netdata : https://${SITE_SUPERVISION}"
render "${KIT_DIR}/configs/nginx/sites/supervision.conf" /etc/nginx/sites-available/supervision.conf
ln -sf /etc/nginx/sites-available/supervision.conf /etc/nginx/sites-enabled/supervision.conf
nginx -t && systemctl reload nginx

log "Sonde de disponibilité (cron, chaque minute) + rapport quotidien"
install -m 750 "${KIT_DIR}/outils/sonde.sh" /usr/local/sbin/sonde.sh
install -m 750 "${KIT_DIR}/outils/rapport-quotidien.sh" /usr/local/sbin/rapport-quotidien.sh
install -m 640 "${KIT_DIR}/config.env" /etc/infra-web.env
echo "ADMIN_USER=\"${ADMIN_USER}\"" >>/etc/infra-web.env     # SUDO_USER n'existe pas dans cron
cat >/etc/cron.d/infra-supervision <<'EOF'
# Sonde : services, sites, disque — redémarre un service tombé et alerte
* * * * * root /usr/local/sbin/sonde.sh >/dev/null 2>&1
# Rapport d'activité envoyé chaque matin
15 7 * * * root /usr/local/sbin/rapport-quotidien.sh >/dev/null 2>&1
EOF
chmod 644 /etc/cron.d/infra-supervision
log "11-supervision : OK"
