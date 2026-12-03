#!/usr/bin/env bash
# importer-ca-navigateur.sh — ajoute l'AC "École" aux navigateurs de TON compte
# (Firefox, Chrome/Chromium). À lancer SANS sudo, depuis ton compte.
# L'AC est limitée à *.ecole.local : elle ne peut valider aucun autre site.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "Lance ce script SANS sudo (depuis ton compte)."; exit 1; }
CA="${1:-$HOME/ecole-ca.crt}"
[[ -f "$CA" ]] || { echo "Introuvable : $CA (copiée par l'étape 06)"; exit 1; }
command -v certutil >/dev/null || { echo "Installe d'abord : sudo apt install libnss3-tools"; exit 1; }
NOM="Ecole Root CA (labo)"

importer() {   # importer <dossier-nss>
  certutil -d "sql:$1" -D -n "$NOM" 2>/dev/null || true
  certutil -d "sql:$1" -A -t "C,," -n "$NOM" -i "$CA"
  echo "  importée dans $1"
}

# Chrome / Chromium / Edge (base NSS partagée de l'utilisateur)
mkdir -p "$HOME/.pki/nssdb"
[[ -f "$HOME/.pki/nssdb/cert9.db" ]] || certutil -N -d "sql:$HOME/.pki/nssdb" --empty-password
importer "$HOME/.pki/nssdb"

# Firefox : un magasin par profil (paquet, snap, flatpak)
for base in "$HOME/.mozilla/firefox" "$HOME/snap/firefox/common/.mozilla/firefox" "$HOME/.var/app/org.mozilla.firefox/.mozilla/firefox"; do
  [[ -d "$base" ]] || continue
  for prof in "$base"/*/; do
    [[ -f "${prof}cert9.db" ]] && importer "${prof%/}"
  done
done
echo "Terminé. Redémarre le navigateur puis ouvre https://www.ecole.local"
