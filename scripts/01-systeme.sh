#!/usr/bin/env bash
# 01-systeme.sh — paquets de base, groupe webadmins
#   Mode hôte : ne change NI le nom d'hôte, NI le fuseau, NI les mises à jour automatiques.
#   Mode serveur : comportement d'origine (hostname, fuseau, compte admin, MAJ auto).
source "$(dirname "$0")/lib.sh"
require_root

if [[ "$MODE_HOTE" != "oui" ]]; then
  log "Nom d'hôte : ${HOSTNAME_FQDN}"
  hostnamectl set-hostname "$SHORT_HOSTNAME"
  grep -q "$HOSTNAME_FQDN" /etc/hosts || \
    sed -i "s/^127\.0\.1\.1.*/127.0.1.1 ${HOSTNAME_FQDN} ${SHORT_HOSTNAME}/" /etc/hosts
  grep -q "^127\.0\.1\.1" /etc/hosts || echo "127.0.1.1 ${HOSTNAME_FQDN} ${SHORT_HOSTNAME}" >>/etc/hosts
  log "Fuseau horaire : ${TIMEZONE}"
  timedatectl set-timezone "$TIMEZONE"
  timedatectl set-ntp true || true
  log "Mise à jour du système"
  apt-get update -q >>"$LOG_FILE" 2>&1
  DEBIAN_FRONTEND=noninteractive apt-get -y -q full-upgrade >>"$LOG_FILE" 2>&1
else
  log "Mode hôte : hostname, fuseau et mises à jour du système laissés tels quels"
  apt-get update -q >>"$LOG_FILE" 2>&1
fi

apt_install curl wget git unzip rsync htop ncdu acl ca-certificates gnupg \
            logrotate cron apache2-utils jq openssl libnss3-tools

log "Compte d'administration : ${ADMIN_USER}"
if ! id "$ADMIN_USER" &>/dev/null; then
  [[ "$MODE_HOTE" != "oui" ]] || die "Utilisateur ${ADMIN_USER} introuvable"
  adduser --disabled-password --gecos "Administrateur systeme" "$ADMIN_USER"
fi
groupadd -f webadmins          # gestionnaires de contenu des sites
usermod -aG webadmins "$ADMIN_USER"
if [[ "$MODE_HOTE" != "oui" ]]; then
  apt_install software-properties-common unattended-upgrades apt-listchanges mailutils
  usermod -aG sudo,adm "$ADMIN_USER"
  if [[ -n "$ADMIN_PUBKEY" ]]; then
    install -d -m 700 -o "$ADMIN_USER" -g "$ADMIN_USER" "/home/${ADMIN_USER}/.ssh"
    echo "$ADMIN_PUBKEY" >"/home/${ADMIN_USER}/.ssh/authorized_keys"
    chown "$ADMIN_USER:$ADMIN_USER" "/home/${ADMIN_USER}/.ssh/authorized_keys"
    chmod 600 "/home/${ADMIN_USER}/.ssh/authorized_keys"
    log "Clé SSH installée pour ${ADMIN_USER}"
  else
    warn "ADMIN_PUBKEY vide : renseigne-la avant 03-ssh.sh, sinon tu risques de perdre l'accès SSH."
  fi
  log "Mises à jour de sécurité automatiques (unattended-upgrades)"
  cp "${KIT_DIR}/configs/apt/20auto-upgrades" /etc/apt/apt.conf.d/20auto-upgrades
  cp "${KIT_DIR}/configs/apt/52unattended-upgrades-local" /etc/apt/apt.conf.d/52unattended-upgrades-local
  systemctl enable --now unattended-upgrades
  log "Journal systemd persistant (limité à 500 Mo)"
  mkdir -p /etc/systemd/journald.conf.d
  printf '[Journal]\nStorage=persistent\nSystemMaxUse=500M\n' >/etc/systemd/journald.conf.d/infra.conf
  systemctl restart systemd-journald
fi

log "01-systeme : OK"
