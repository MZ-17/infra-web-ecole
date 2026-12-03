#!/usr/bin/env bash
# 05-pile-lemp.sh — Nginx + MariaDB + PHP-FPM (pile LEMP)
source "$(dirname "$0")/lib.sh"
require_root

log "Installation de Nginx, MariaDB et PHP ${PHP_VERSION}-FPM"
apt_install nginx mariadb-server mariadb-client \
  "php${PHP_VERSION}-fpm" "php${PHP_VERSION}-cli" "php${PHP_VERSION}-mysql" "php${PHP_VERSION}-curl" \
  "php${PHP_VERSION}-gd" "php${PHP_VERSION}-intl" "php${PHP_VERSION}-mbstring" \
  "php${PHP_VERSION}-xml" "php${PHP_VERSION}-zip" "php${PHP_VERSION}-opcache" \
  "php${PHP_VERSION}-bcmath"
# Imagick est facultatif pour WordPress : on n'échoue pas s'il est absent du dépôt
apt_install php-imagick || warn "php-imagick indisponible : WordPress utilisera GD (sans impact)"

log "Sécurisation de MariaDB (équivalent mysql_secure_installation)"
# root se connecte via unix_socket (pas de mot de passe réseau)
mariadb <<'SQL'
DELETE FROM mysql.global_priv WHERE User='';
DELETE FROM mysql.global_priv WHERE User='root' AND Host NOT IN ('localhost','127.0.0.1','::1');
DROP DATABASE IF EXISTS test;
DELETE FROM mysql.db WHERE Db='test' OR Db='test\\_%';
FLUSH PRIVILEGES;
SQL
cp "${KIT_DIR}/configs/mariadb/60-infra.cnf" /etc/mysql/mariadb.conf.d/60-infra.cnf
if [[ "$MODE_HOTE" == "oui" ]]; then
  # PC personnel : on ne réserve pas 1 Go à MariaDB
  sed -i "s/^innodb_buffer_pool_size .*/innodb_buffer_pool_size = ${INNODB_POOL}/" /etc/mysql/mariadb.conf.d/60-infra.cnf
fi
mkdir -p /var/log/mysql; chown mysql:adm /var/log/mysql 2>/dev/null || true
systemctl restart mariadb

log "Configuration PHP (php.ini durci + OPcache)"
cp "${KIT_DIR}/configs/php/99-infra.ini" "/etc/php/${PHP_VERSION}/fpm/conf.d/99-infra.ini"
sed -i "s|^date.timezone = .*|date.timezone = ${TIMEZONE}|; s|^; /etc/php/[0-9.]*/|; /etc/php/${PHP_VERSION}/|" "/etc/php/${PHP_VERSION}/fpm/conf.d/99-infra.ini"

log "Configuration Nginx globale"
cp "${KIT_DIR}/configs/nginx/nginx.conf" /etc/nginx/nginx.conf
mkdir -p /etc/nginx/snippets
cp "${KIT_DIR}"/configs/nginx/snippets/*.conf /etc/nginx/snippets/
cp "${KIT_DIR}"/configs/nginx/conf.d/*.conf /etc/nginx/conf.d/
rm -f /etc/nginx/sites-enabled/default

# Site par défaut : refuse toute requête dont le Host est inconnu (scan d'IP)
cp "${KIT_DIR}/configs/nginx/sites/00-default.conf" /etc/nginx/sites-available/00-default.conf
ln -sf /etc/nginx/sites-available/00-default.conf /etc/nginx/sites-enabled/00-default.conf

# Cert provisoire pour le bloc par défaut 443 (remplacé à l'étape TLS)
if [[ ! -f /etc/ssl/private/default.key ]]; then
  openssl req -x509 -nodes -newkey rsa:2048 -days 3650 -subj "/CN=default" \
    -keyout /etc/ssl/private/default.key -out /etc/ssl/certs/default.crt 2>/dev/null
fi

mkdir -p /var/cache/nginx/fastcgi
nginx -t
systemctl enable --now nginx mariadb "php${PHP_VERSION}-fpm"
systemctl reload nginx
systemctl restart "php${PHP_VERSION}-fpm"
log "05-pile-lemp : OK ($(nginx -v 2>&1), $(mariadb --version | awk '{print $5}' | tr -d ,), PHP $(php -r 'echo PHP_VERSION;'))"
