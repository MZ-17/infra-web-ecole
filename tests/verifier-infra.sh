#!/usr/bin/env bash
# verifier-infra.sh — recette automatique : affiche OK/KO pour chaque contrôle.
# À lancer sur le serveur (sudo). Sert de base au rapport de tests.
set -uo pipefail
# shellcheck disable=SC1091
source /etc/infra-web.env 2>/dev/null || source "$(dirname "$0")/../config.env"
OK=0; KO=0
check() {  # check "<description>" <commande...>
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then printf '  \e[32mOK\e[0m  %s\n' "$desc"; OK=$((OK+1))
  else printf '  \e[31mKO\e[0m  %s\n' "$desc"; KO=$((KO+1)); fi
}
code() { curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$@"; }
hdr()  { curl -sI --max-time 10 "$1" | tr -d '\r'; }

echo "== Services =="
SERVICES=(nginx "php${PHP_VERSION}-fpm" mariadb fail2ban ssh netdata cron)
[[ "${MODE_HOTE:-non}" != "oui" || "${PARE_FEU:-oui}" == "oui" ]] && SERVICES+=(ufw)
[[ "${MODE_HOTE:-non}" != "oui" ]] && SERVICES+=(unattended-upgrades)
for s in "${SERVICES[@]}"; do
  check "service $s actif" systemctl is-active --quiet "$s"
  check "service $s activé au démarrage" systemctl is-enabled --quiet "$s"
done

echo "== Réseau et pare-feu =="
if [[ "${MODE_HOTE:-non}" != "oui" || "${PARE_FEU:-oui}" == "oui" ]]; then
  check "UFW actif" bash -c "ufw status | grep -q 'Status: active'"
  check "politique entrante = deny" bash -c "ufw status verbose | grep -q 'deny (incoming)'"
fi
if [[ "${MODE_HOTE:-non}" == "oui" ]]; then
  # Sur un PC personnel il y a d'autres services : on contrôle seulement CEUX DU KIT
  for port in 3306 19999 8089 "${SSH_PORT}"; do
    check "port ${port} non exposé publiquement" bash -c "! ss -Htln 'sport = :${port}' | awk '{print \$4}' | grep -vE '^(127\.|\[::1\]|\[::ffff:127)' | grep -q ."
  done
  check "Nginx écoute en 80 et 443" bash -c "ss -Htln | grep -q ':80 ' && ss -Htln | grep -q ':443 '"
else
  check "seuls ${SSH_PORT}/80/443 ouverts (TCP en écoute publique)" bash -c \
    "! ss -Htln | awk '{print \$4}' | grep -vE '^(127\.|\[::1\]|\[::ffff:127)' | grep -vE ':(${SSH_PORT}|80|443)\$'"
fi
check "MariaDB n'écoute qu'en local" bash -c "ss -Htln | grep ':3306' | grep -q '127.0.0.1'"
check "Netdata n'écoute qu'en local" bash -c "ss -Htln 'sport = :19999' | awk '{print \$4}' | grep -q . && ! ss -Htln 'sport = :19999' | awk '{print \$4}' | grep -vE '^(127\.|\[::1\])' | grep -q ."

echo "== SSH =="
check "connexion root interdite" bash -c "sshd -T | grep -q '^permitrootlogin no'"
if [[ "${MODE_HOTE:-non}" == "oui" ]]; then
  check "SSH n'écoute qu'en local" bash -c "! ss -Htln 'sport = :${SSH_PORT}' | awk '{print \$4}' | grep -vE '^(127\.|\[::1\])' | grep -q ."
else
  check "mot de passe désactivé" bash -c "sshd -T | grep -q '^passwordauthentication no'"
fi
check "max 3 tentatives" bash -c "sshd -T | grep -q '^maxauthtries 3'"

echo "== HTTP/HTTPS =="
for site in "$SITE_VITRINE" "$SITE_PORTAIL" "$SITE_DOCS"; do
  R="--resolve ${site}:443:127.0.0.1 --resolve ${site}:80:127.0.0.1"
  # shellcheck disable=SC2086
  check "$site : HTTP redirige vers HTTPS (301)" bash -c "[[ \$(curl -s -o /dev/null -w '%{http_code}' $R http://${site}/) == 301 ]]"
  # shellcheck disable=SC2086
  check "$site : certificat valide (chaîne vérifiée)" curl -s -o /dev/null $R --max-time 10 "https://${site}/"
  # shellcheck disable=SC2086
  check "$site : en-tête HSTS" bash -c "curl -sI $R -u x:x https://${site}/ | grep -qi '^strict-transport-security'"
  # shellcheck disable=SC2086
  check "$site : X-Content-Type-Options" bash -c "curl -sI $R -u x:x https://${site}/ | grep -qi '^x-content-type-options: nosniff'"
  # shellcheck disable=SC2086
  check "$site : version Nginx masquée" bash -c "! curl -sI $R https://${site}/ | grep -qi '^server: nginx/'"
done
check "TLS 1.0/1.1 refusés" bash -c "! openssl s_client -connect 127.0.0.1:443 -servername ${SITE_PORTAIL} -tls1_1 </dev/null 2>/dev/null | grep -q 'BEGIN CERTIFICATE'"
check "Host inconnu -> connexion coupée (444)" bash -c "[[ \$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1/) == 000 ]]"
check "portail : sante.php répond 200" bash -c "[[ \$(curl -s -o /dev/null -w '%{http_code}' --resolve ${SITE_PORTAIL}:443:127.0.0.1 https://${SITE_PORTAIL}/sante.php) == 200 ]]"
check "portail : config/ inaccessible (hors racine web)" bash -c "[[ \$(curl -s -o /dev/null -w '%{http_code}' --resolve ${SITE_PORTAIL}:443:127.0.0.1 https://${SITE_PORTAIL}/../config/config.php) != 200 ]]"
check "vitrine : xmlrpc.php bloqué (403)" bash -c "[[ \$(curl -s -o /dev/null -w '%{http_code}' --resolve ${SITE_VITRINE}:443:127.0.0.1 https://${SITE_VITRINE}/xmlrpc.php) == 403 ]]"
check "vitrine : fichiers .sql/.env bloqués" bash -c "[[ \$(curl -s -o /dev/null -w '%{http_code}' --resolve ${SITE_VITRINE}:443:127.0.0.1 https://${SITE_VITRINE}/dump.sql) == 403 ]]"
check "docs : authentification exigée (401)" bash -c "[[ \$(curl -s -o /dev/null -w '%{http_code}' --resolve ${SITE_DOCS}:443:127.0.0.1 https://${SITE_DOCS}/) == 401 ]]"
check "gzip actif" bash -c "curl -s -H 'Accept-Encoding: gzip' -I --resolve ${SITE_PORTAIL}:443:127.0.0.1 https://${SITE_PORTAIL}/assets/style.css | grep -qi 'content-encoding: gzip'"

echo "== Bases de données =="
check "base WordPress présente" mariadb -e "USE \`${DB_WP_NAME}\`"
check "base portail présente" mariadb -e "USE \`${DB_PORTAIL_NAME}\`"
check "pas d'utilisateur anonyme" bash -c "[[ \$(mariadb -N -e \"SELECT COUNT(*) FROM mysql.user WHERE User=''\") == 0 ]]"
check "portail_app n'a pas de droit DROP" bash -c "! mariadb -N -e \"SHOW GRANTS FOR '${DB_PORTAIL_USER}'@'localhost'\" | grep -q 'ALL PRIVILEGES\|DROP'"

echo "== Droits et cloisonnement =="
check "pools PHP sous utilisateurs dédiés" bash -c "ps -eo user:20,cmd | grep -q '^site-portail.*php-fpm' && ps -eo user:20,cmd | grep -q '^site-vitrine.*php-fpm'"
check "config portail non lisible par www-data" bash -c "! sudo -u www-data cat /srv/www/portail/config/config.php"
check "code portail non modifiable par le pool PHP" bash -c "! sudo -u site-portail touch /srv/www/portail/public/test-ecriture"
check "uploads portail inscriptibles par le pool" sudo -u site-portail test -w /srv/www/portail/storage/uploads
[[ "${MODE_HOTE:-non}" == "oui" ]] || check "compte root verrouillé" bash -c "passwd -S root | grep -q ' L '"

echo "== Sécurité active =="
for j in sshd nginx-http-auth wordpress-login portail-login recidive; do
  check "prison fail2ban $j" fail2ban-client status "$j"
done
[[ "${MODE_HOTE:-non}" == "oui" ]] || check "MAJ de sécurité automatiques" bash -c "grep -q 'Unattended-Upgrade \"1\"' /etc/apt/apt.conf.d/20auto-upgrades"

echo "== Sauvegardes et supervision =="
check "sauvegarde de moins de 26 h" bash -c "find ${BACKUP_DIR}/daily -mindepth 1 -maxdepth 1 -mmin -1560 | grep -q ."
check "intégrité dernière sauvegarde" /usr/local/sbin/restauration.sh verifier
check "cron sauvegarde planifié" test -f /etc/cron.d/infra-sauvegarde
check "cron sonde planifié" test -f /etc/cron.d/infra-supervision
check "Netdata répond" bash -c "curl -sf http://127.0.0.1:19999/api/v1/info"

echo; echo "Résultat : ${OK} OK / ${KO} KO"
[[ $KO -eq 0 ]]
