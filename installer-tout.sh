#!/usr/bin/env bash
# installer-tout.sh — enchaîne toutes les étapes (Debian 13, en root via sudo)
# Chaque étape est rejouable seule : sudo ./scripts/05-pile-lemp.sh
# Usage : sudo ./installer-tout.sh [--oui]     (--oui : pas de question de confirmation)
set -euo pipefail
cd "$(dirname "$0")"
[[ $EUID -eq 0 ]] || { echo "Lance-moi avec sudo."; exit 1; }
source ./config.env

if [[ "$MODE_HOTE" == "oui" ]]; then
  [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != "root" ]] || { echo "Lance-moi avec 'sudo' depuis TON compte (pas en root direct)."; exit 1; }
else
  [[ -n "$ADMIN_PUBKEY" ]] || { echo "Renseigne ADMIN_PUBKEY dans config.env avant de lancer l'installation."; exit 1; }
fi

bash ./scripts/00-verifier-hote.sh

if [[ "${1:-}" != "--oui" ]]; then
  echo
  echo "Ce script va installer Nginx, MariaDB, PHP ${PHP_VERSION}, Fail2ban, Netdata, créer des sites"
  echo "dans /srv/www et des tâches cron. Un snapshot (Timeshift) avant est une bonne idée."
  read -rp "Continuer ? (tape oui) " rep
  [[ "$rep" == "oui" ]] || { echo "Annulé."; exit 1; }
fi

ETAPES=(01-systeme 02-reseau 03-ssh 04-parefeu 05-pile-lemp 06-tls 07-sites 08-deploiement 09-sftp 10-securite 11-supervision 12-sauvegardes)
for e in "${ETAPES[@]}"; do
  echo; echo "==================== ${e} ===================="
  bash "./scripts/${e}.sh"
done
echo; echo "==================== Vérification finale ===================="
bash ./tests/verifier-infra.sh || true
echo
echo "Secrets générés      : /root/.infra-secrets.env"
echo "Comptes portail démo : /root/portail-comptes-demo.txt"
echo "Comptes SFTP         : /root/sftp-comptes.txt"
if [[ "$MODE_HOTE" == "oui" ]]; then
  echo
  echo "Dernière étape (NON root, depuis ton compte) : ./outils/importer-ca-navigateur.sh"
  echo "Puis ouvre : https://www.${DOMAIN}  https://portail.${DOMAIN}"
  echo "Ferme et rouvre ta session pour que le groupe 'webadmins' soit pris en compte."
fi
