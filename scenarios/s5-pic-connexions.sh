#!/usr/bin/env bash
# S5 — pic de connexions (publication des résultats). À lancer depuis un POSTE CLIENT.
# Mesure AVANT/APRÈS : lancer une fois avec le cache désactivé, puis activé.
# Usage : ./s5-pic-connexions.sh [domaine]
set -euo pipefail
D="${1:-ecole.local}"
DIR="$(dirname "$0")"
echo "== Page d'accueil du site vitrine (WordPress, cache FastCGI) =="
"$DIR/../tests/test-charge.sh" "https://www.${D}/" 5000 200
echo
echo "== Portail : page dynamique PHP + requête SQL (sante.php) =="
"$DIR/../tests/test-charge.sh" "https://portail.${D}/sante.php" 3000 100
cat <<EOT

Pendant le test, montrer sur Netdata : nginx requests/s, php-fpm active processes,
CPU, et 'X-Cache: HIT' via : curl -sI https://www.${D}/ | grep X-Cache
Pour la mesure "avant", commenter 'fastcgi_cache VITRINE;' dans vitrine.conf + reload.
IMPORTANT : la limitation de débit Nginx (20 req/s par IP) bloquerait le test (réponses 429).
Ajouter l'IP du poste de test dans le bloc "geo" de /etc/nginx/nginx.conf, puis reload.
Montrer aussi l'inverse : sans exception, Nginx renvoie des 429 => protection anti-flood.
EOT
