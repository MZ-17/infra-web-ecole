#!/usr/bin/env bash
# maj-wordpress.sh — met à jour WordPress (cœur, extensions, thèmes) puis rétablit les droits.
# Les fichiers appartiennent à root (le site ne peut pas modifier son propre code),
# donc la mise à jour se fait en root via WP-CLI, après une sauvegarde.
set -euo pipefail
WP="/usr/local/bin/wp --path=/srv/www/vitrine/public --allow-root"
/usr/local/sbin/sauvegarde.sh >/dev/null
$WP core update
$WP core update-db
$WP plugin update --all
$WP theme update --all
$WP language core update || true
chown -R root:site-vitrine /srv/www/vitrine/public
find /srv/www/vitrine/public -type d -exec chmod 750 {} +
find /srv/www/vitrine/public -type f -exec chmod 640 {} +
chown -R site-vitrine:site-vitrine /srv/www/vitrine/public/wp-content/uploads
setfacl -R -m u:www-data:rX -m g:webadmins:rwX /srv/www/vitrine/public
find /var/cache/nginx/fastcgi -type f -delete      # purge du cache des pages
echo "WordPress à jour : $($WP core version)"
