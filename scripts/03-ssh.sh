#!/usr/bin/env bash
# 03-ssh.sh — durcissement SSH
#   Mode hôte : SSH écoute seulement en local, root interdit, 3 essais max, chroot SFTP.
#               Ton accès (mot de passe/clé) pour TON compte n'est pas modifié.
#   Mode serveur : clés uniquement, root interdit (comportement d'origine).
source "$(dirname "$0")/lib.sh"
require_root

apt_install openssh-server
groupadd -f sftpusers

if [[ "$MODE_HOTE" == "oui" ]]; then
  LIGNES=""
  for a in $SSH_LISTEN; do LIGNES+="ListenAddress ${a}"$'\n'; done
  export SSH_LISTEN_LINES="${LIGNES%$'\n'}"
  render "${KIT_DIR}/configs/ssh/99-durcissement-hote.conf" /etc/ssh/sshd_config.d/99-durcissement.conf
else
  AUTH_KEYS="/home/${ADMIN_USER}/.ssh/authorized_keys"
  [[ -s "$AUTH_KEYS" ]] || die "Aucune clé dans ${AUTH_KEYS} : je refuse de couper l'accès par mot de passe."
  render "${KIT_DIR}/configs/ssh/99-durcissement.conf" /etc/ssh/sshd_config.d/99-durcissement.conf
fi

sshd -t || { rm -f /etc/ssh/sshd_config.d/99-durcissement.conf; die "Configuration SSH invalide, fichier retiré, rien n'a été redémarré."; }

# Debian utilise ssh.service ; si une activation par socket existe, on la désactive
# pour que ListenAddress soit bien respecté.
if systemctl list-unit-files ssh.socket &>/dev/null && systemctl is-enabled --quiet ssh.socket 2>/dev/null; then
  systemctl disable --now ssh.socket
fi
systemctl enable ssh
systemctl restart ssh
if [[ "$MODE_HOTE" == "oui" ]]; then
  log "SSH : écoute sur ${SSH_LISTEN} uniquement (port ${SSH_PORT}), root interdit, 3 essais max, groupe sftpusers chrooté"
  ss -Htlnp "sport = :${SSH_PORT}" | tee -a "$LOG_FILE" || true
else
  log "SSH durci : clés uniquement, root interdit, port ${SSH_PORT}"
  warn "Ouvre une NOUVELLE session SSH pour vérifier avant de fermer celle-ci."
fi
