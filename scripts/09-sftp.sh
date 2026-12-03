#!/usr/bin/env bash
# 09-sftp.sh — comptes SFTP chrootés pour les gestionnaires de contenu
# Usage : ./09-sftp.sh <login> <vitrine|docs|portail> [<login> <site> ...]
#         (sans argument : crée le compte de démo "redacteur" sur vitrine + docs)
source "$(dirname "$0")/lib.sh"
require_root
groupadd -f sftpusers

creer_compte_sftp() {
  local login="$1"; shift
  local base="/srv/sftp/${login}"
  if ! id "$login" &>/dev/null; then
    useradd --no-create-home --home-dir / --shell /usr/sbin/nologin -G sftpusers,webadmins "$login"
    local pass; pass="$(gen_pass)"
    echo "${login}:${pass}" | chpasswd
    echo "SFTP ${login} : ${pass}" >>/root/sftp-comptes.txt; chmod 600 /root/sftp-comptes.txt
    log "Compte SFTP ${login} créé (mot de passe dans /root/sftp-comptes.txt)"
  fi
  # Le chroot doit appartenir à root et ne pas être inscriptible par l'utilisateur
  install -d -m 755 -o root -g root "$base"
  for site in "$@"; do
    install -d -m 755 -o root -g root "${base}/${site}"
    # bind mount : l'utilisateur voit uniquement le dossier public du site
    local src="/srv/www/${site}/public"
    [[ "$site" == "portail" ]] && src="/srv/www/portail/public/assets"
    if ! grep -q " ${base}/${site} " /etc/fstab; then
      echo "${src} ${base}/${site} none bind,nofail 0 0" >>/etc/fstab
    fi
    mountpoint -q "${base}/${site}" || mount "${base}/${site}"
    log "  ${login} -> ${site} (${src})"
  done
}

if [[ $# -eq 0 ]]; then
  creer_compte_sftp redacteur vitrine docs
else
  while [[ $# -ge 2 ]]; do creer_compte_sftp "$1" "$2"; shift 2; done
fi
systemctl daemon-reload
systemctl reload ssh
log "09-sftp : OK — test : sftp redacteur@${SITE_VITRINE}"
