#!/usr/bin/env bash
# 07-sites.sh — hôtes virtuels : utilisateurs, dossiers, pools PHP, bases, server blocks
source "$(dirname "$0")/lib.sh"
require_root

ensure_secret DB_WP_PASS
ensure_secret DB_PORTAIL_PASS
ensure_secret HTPASSWD_DOCS_PASS
ensure_secret HTPASSWD_SUPERVISION_PASS

apt_install apache2-utils acl
mkdir -p /srv/www /var/log/php-fpm /etc/nginx/htpasswd

# ---------------------------------------------------------------------
# create_site <dossier> <utilisateur> <pool_max_children>
#   - utilisateur système sans shell, propriétaire de rien sauf des
#     dossiers où le site DOIT écrire (moindre privilège)
#   - code : root:<user> en lecture seule, + ACL rw pour le groupe webadmins
# ---------------------------------------------------------------------
create_site() {
  local dir="$1" user="$2" children="$3"
  log "Site ${dir} (utilisateur ${user})"
  id "$user" &>/dev/null || useradd --system --no-create-home --home-dir "/srv/www/${dir}" \
                                    --shell /usr/sbin/nologin "$user"
  install -d -m 750 -o root -g "$user" "/srv/www/${dir}" "/srv/www/${dir}/public"
  install -d -m 700 -o "$user" -g "$user" "/var/lib/php/${user}"
  setfacl -R -m g:webadmins:rwX "/srv/www/${dir}"
  setfacl -R -d -m g:webadmins:rwX -d -m g:"$user":rX "/srv/www/${dir}"
  # Nginx (www-data) doit pouvoir lire les fichiers statiques
  setfacl -R -m u:www-data:rX "/srv/www/${dir}"
  setfacl -R -d -m u:www-data:rX "/srv/www/${dir}"

  POOL_NAME="$user" POOL_USER="$user" SITE_DIR="$dir" POOL_MAX_CHILDREN="$children" \
    render "${KIT_DIR}/configs/php/pool.conf.tpl" "/etc/php/${PHP_VERSION}/fpm/pool.d/${user}.conf"
}

create_site vitrine site-vitrine 20
create_site portail site-portail 30
log "Site docs (statique, pas de PHP)"
install -d -m 755 /srv/www/docs/public
setfacl -R -m g:webadmins:rwX -d -m g:webadmins:rwX /srv/www/docs

rm -f "/etc/php/${PHP_VERSION}/fpm/pool.d/www.conf"   # pool par défaut inutile
php-fpm"${PHP_VERSION}" -t
systemctl restart "php${PHP_VERSION}-fpm"

# ---------------------------------------------------------------------
# Bases de données : une base + un utilisateur dédié par application,
# droits limités à SA base, connexion uniquement depuis localhost.
# ---------------------------------------------------------------------
log "Bases de données et utilisateurs dédiés"
mariadb <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_WP_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_WP_USER}'@'localhost' IDENTIFIED BY '${DB_WP_PASS}';
GRANT ALL PRIVILEGES ON \`${DB_WP_NAME}\`.* TO '${DB_WP_USER}'@'localhost';

CREATE DATABASE IF NOT EXISTS \`${DB_PORTAIL_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_PORTAIL_USER}'@'localhost' IDENTIFIED BY '${DB_PORTAIL_PASS}';
GRANT SELECT, INSERT, UPDATE, DELETE ON \`${DB_PORTAIL_NAME}\`.* TO '${DB_PORTAIL_USER}'@'localhost';

-- Compte de sauvegarde en lecture seule (utilisé par backup.sh via socket)
CREATE USER IF NOT EXISTS 'backup'@'localhost' IDENTIFIED VIA unix_socket;
GRANT SELECT, SHOW VIEW, TRIGGER, LOCK TABLES, EVENT, RELOAD ON *.* TO 'backup'@'localhost';
FLUSH PRIVILEGES;
SQL

# ---------------------------------------------------------------------
# Authentification HTTP pour docs et supervision
# ---------------------------------------------------------------------
htpasswd -bcB /etc/nginx/htpasswd/docs enseignant "$HTPASSWD_DOCS_PASS" 2>/dev/null
htpasswd -bcB /etc/nginx/htpasswd/supervision "$ADMIN_USER" "$HTPASSWD_SUPERVISION_PASS" 2>/dev/null
chown root:www-data /etc/nginx/htpasswd/*; chmod 640 /etc/nginx/htpasswd/*

# ---------------------------------------------------------------------
# Server blocks Nginx
# ---------------------------------------------------------------------
for s in vitrine portail docs; do
  render "${KIT_DIR}/configs/nginx/sites/${s}.conf" "/etc/nginx/sites-available/${s}.conf"
  ln -sf "/etc/nginx/sites-available/${s}.conf" "/etc/nginx/sites-enabled/${s}.conf"
done
# Page d'accueil provisoire de l'espace documents
cat >/srv/www/docs/public/LISEZMOI.txt <<'EOF'
Espace documents de l'établissement.
Déposez les fichiers par SFTP (compte gestionnaire) dans le dossier docs/.
EOF

nginx -t
systemctl reload nginx
log "07-sites : OK — https://${SITE_VITRINE}  https://${SITE_PORTAIL}  https://${SITE_DOCS}"
