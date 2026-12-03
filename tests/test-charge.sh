#!/usr/bin/env bash
# test-charge.sh — simule le pic de connexions d'une publication de résultats
# À lancer depuis un poste CLIENT (pas le serveur) : apt install apache2-utils
# Usage : ./test-charge.sh <url> [requêtes] [concurrence]
#   ex  : ./test-charge.sh https://www.ecole.local/ 5000 200
#         ./test-charge.sh https://portail.ecole.local/login.php 2000 100
set -euo pipefail
URL="${1:?URL requise}"; N="${2:-3000}"; C="${3:-100}"
OUT="resultats-charge-$(date +%F_%H%M%S).txt"
command -v ab >/dev/null || { echo "Installe apache2-utils (ab)"; exit 1; }

echo "Test : $N requêtes, $C simultanées sur $URL" | tee "$OUT"
# -k keep-alive, -l accepte les longueurs variables (pages dynamiques)
ab -k -l -n "$N" -c "$C" "$URL" 2>&1 | tee -a "$OUT" | \
  grep -E "Requests per second|Time per request|Failed requests|Non-2xx|Complete requests|50%|95%|99%|100%"
echo
echo "Résultats complets : $OUT"
echo "À relever dans le rapport : req/s, temps médian (50%), 95e centile, requêtes en échec."
