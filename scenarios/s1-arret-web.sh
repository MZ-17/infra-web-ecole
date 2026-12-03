#!/usr/bin/env bash
# S1 — arrêt brutal du service web
set -euo pipefail
echo "[Panne] kill -9 de tous les processus Nginx à $(date +%T)"
pkill -9 nginx || true
sleep 1
systemctl is-active nginx || echo "Nginx est ARRÊTÉ — le site ne répond plus."
echo "Attends au plus 60 s : la sonde (cron) va détecter et redémarrer Nginx."
for i in $(seq 1 70); do
  if systemctl is-active --quiet nginx; then
    echo "[Résolu] Nginx de nouveau actif après ${i} s"; break; fi
  sleep 1
done
echo "--- Trace de la sonde ---"; grep nginx /var/log/infra-sonde.log | tail -3
echo "--- Journal systemd ---";   journalctl -u nginx -n 5 --no-pager
