#!/usr/bin/env bash
# 08-deploiement.sh — WordPress (site vitrine) + portail étudiant
source "$(dirname "$0")/lib.sh"
require_root
ensure_secret WP_ADMIN_PASS

# =====================================================================
# 1) Site vitrine : WordPress installé avec WP-CLI
# =====================================================================
if ! command -v wp &>/dev/null; then
  log "Installation de WP-CLI"
  curl -fsSL -o /usr/local/bin/wp https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar
  chmod +x /usr/local/bin/wp
fi
WP="/usr/local/bin/wp --path=/srv/www/vitrine/public --allow-root"

if [[ ! -f /srv/www/vitrine/public/wp-config.php ]]; then
  log "Téléchargement de WordPress (fr_FR)"
  $WP core download --locale=fr_FR
  $WP config create --dbname="$DB_WP_NAME" --dbuser="$DB_WP_USER" --dbpass="$DB_WP_PASS" \
      --dbhost=localhost --dbcharset=utf8mb4 --skip-check --extra-php <<'PHP'
define('DISALLOW_FILE_EDIT', true);   // pas d'éditeur de code dans l'admin
define('DISALLOW_FILE_MODS', true);   // MAJ/plugins uniquement via WP-CLI par l'admin
define('FORCE_SSL_ADMIN', true);
define('WP_AUTO_UPDATE_CORE', 'minor');
define('WP_POST_REVISIONS', 10);
PHP
  $WP core install --url="https://${SITE_VITRINE}" --title="Établissement — Site officiel" \
      --admin_user="webmaster" --admin_password="$WP_ADMIN_PASS" \
      --admin_email="$ALERT_EMAIL" --skip-email
  $WP option update blogdescription "Formations, inscriptions et actualités"
  $WP rewrite structure '/%postname%/'
  $WP post create --post_type=page --post_status=publish --post_title="Inscriptions" \
      --post_content="Les inscriptions se font en ligne sur le portail étudiant : https://${SITE_PORTAIL}"
  $WP post create --post_type=page --post_status=publish --post_title="Formations" \
      --post_content="Licence Informatique, Licence Gestion, BTS SIO…"
  $WP post create --post_type=page --post_status=publish --post_title="Contact" \
      --post_content="Secrétariat : secretariat@${DOMAIN}"
  log "Compte WordPress : webmaster (mot de passe dans ${SECRETS_FILE})"
fi

log "Droits WordPress : code en lecture seule, uploads inscriptibles"
chown -R root:site-vitrine /srv/www/vitrine/public
find /srv/www/vitrine/public -type d -exec chmod 750 {} +
find /srv/www/vitrine/public -type f -exec chmod 640 {} +
install -d -o site-vitrine -g site-vitrine -m 750 /srv/www/vitrine/public/wp-content/uploads
chown -R site-vitrine:site-vitrine /srv/www/vitrine/public/wp-content/uploads
setfacl -R -m u:www-data:rX -m g:webadmins:rwX /srv/www/vitrine/public

# =====================================================================
# 2) Portail étudiant
# =====================================================================
log "Déploiement du portail étudiant"
APP=/srv/www/portail
rsync -a --delete --exclude 'config/config.php' --exclude 'storage/' \
      "${KIT_DIR}/apps/portail/" "$APP/"
install -d -o site-portail -g site-portail -m 750 "$APP/storage" "$APP/storage/uploads"

if [[ ! -f "$APP/config/config.php" ]]; then
  render "$APP/config/config.sample.php" "$APP/config/config.php"
fi
chown -R root:site-portail "$APP/public" "$APP/src" "$APP/config" "$APP/sql" "$APP/bin"
find "$APP/public" "$APP/src" "$APP/config" "$APP/sql" "$APP/bin" -type d -exec chmod 750 {} +
find "$APP/public" "$APP/src" "$APP/config" "$APP/sql" "$APP/bin" -type f -exec chmod 640 {} +
setfacl -R -m u:www-data:rX "$APP/public"          # Nginx sert les assets
setfacl -m u:www-data:--x "$APP"                    # traverser, sans lister
setfacl -R -x u:www-data "$APP/config" "$APP/storage" 2>/dev/null || true  # Nginx ne lit JAMAIS la config

log "Création du schéma de la base ${DB_PORTAIL_NAME}"
mariadb "$DB_PORTAIL_NAME" <"$APP/sql/schema.sql"

if [[ "$(mariadb -N "$DB_PORTAIL_NAME" -e 'SELECT COUNT(*) FROM utilisateurs')" == "0" ]]; then
  log "Comptes de démonstration (mots de passe enregistrés dans /root/portail-comptes-demo.txt)"
  sudo -u site-portail php "$APP/bin/creer-donnees-demo.php" | tee /root/portail-comptes-demo.txt
  chmod 600 /root/portail-comptes-demo.txt
fi

systemctl reload "php${PHP_VERSION}-fpm"
log "08-deploiement : OK"
