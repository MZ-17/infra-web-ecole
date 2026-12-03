#!/usr/bin/env bash
# S3 — suppression accidentelle du portail puis restauration
set -euo pipefail
echo "[Préparation] sauvegarde fraîche"; /usr/local/sbin/sauvegarde.sh >/dev/null
echo "[Panne] rm -rf /srv/www/portail/public à $(date +%T)"
rm -rf /srv/www/portail/public
code=$(curl -s -o /dev/null -w '%{http_code}' --resolve portail.ecole.local:443:127.0.0.1 https://portail.ecole.local/sante.php || true)
echo "Le portail répond maintenant : HTTP ${code}"
read -rp "Appuie sur Entrée pour restaurer depuis la sauvegarde… "
debut=$(date +%s)
/usr/local/sbin/restauration.sh site portail
code=$(curl -s -o /dev/null -w '%{http_code}' --resolve portail.ecole.local:443:127.0.0.1 https://portail.ecole.local/sante.php || true)
echo "[Résolu] portail : HTTP ${code} — restauration en $(( $(date +%s) - debut )) s"
