#!/usr/bin/env bash
# S2 — saturation du disque, SANS risque pour ton système :
# on remplit un petit disque de démonstration (fichier image monté sur /srv/demo-disque),
# jamais ton vrai disque.
# Usage : sudo s2-disque-plein.sh            (crée le disque de démo si besoin, puis le remplit à 96 %)
#         sudo s2-disque-plein.sh nettoyer   (supprime le fichier fautif)
#         sudo s2-disque-plein.sh supprimer  (démonte et efface le disque de démo)
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Lance avec sudo."; exit 1; }
source /etc/infra-web.env
IMG=/var/lib/infra-demo/disque.img
MNT=/srv/demo-disque
F="$MNT/fuite-application.log"

case "${1:-}" in
  nettoyer)
    rm -f "$F"; echo "[Résolu] fichier supprimé"; df -h "$MNT"; exit 0;;
  supprimer)
    mountpoint -q "$MNT" && umount "$MNT"
    rm -rf /var/lib/infra-demo; rmdir "$MNT" 2>/dev/null || true
    echo "Disque de démo supprimé."; exit 0;;
esac

if ! mountpoint -q "$MNT"; then
  mkdir -p /var/lib/infra-demo "$MNT"
  [[ -f "$IMG" ]] || { truncate -s "${DEMO_DISQUE_MO:-300}M" "$IMG"; mkfs.ext4 -q -F -m 0 "$IMG"; }
  mount -o loop "$IMG" "$MNT"
  echo "Disque de démonstration monté sur $MNT (${DEMO_DISQUE_MO:-300} Mo)"
fi
total=$(df --output=size -B1 "$MNT" | tail -1); utilise=$(df --output=used -B1 "$MNT" | tail -1)
cible=$(( total * 96 / 100 - utilise ))
(( cible > 0 )) || { echo "Disque de démo déjà au-delà de 96 %"; exit 0; }
echo "[Panne] création de $F ($(( cible / 1024 / 1024 )) Mo) pour atteindre 96 %"
fallocate -l "$cible" "$F"
df -h "$MNT"
echo "Observer : alerte Netdata (espace disque) et la sonde (<= 1 min) : grep disque /var/log/infra-sonde.log"
echo "Diagnostic attendu en démo : du -xh $MNT --max-depth=1 | sort -rh | head"
echo "Résolution : sudo $0 nettoyer"
