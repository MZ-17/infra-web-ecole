#!/usr/bin/env bash
# lib.sh — fonctions communes à tous les scripts d'installation
set -Eeuo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SECRETS_FILE="/root/.infra-secrets.env"
LOG_FILE="/var/log/infra-install.log"

# shellcheck source=../config.env
source "${KIT_DIR}/config.env"
# shellcheck disable=SC1090
[[ -f "$SECRETS_FILE" ]] && source "$SECRETS_FILE"

C_OK=$'\e[32m'; C_WARN=$'\e[33m'; C_ERR=$'\e[31m'; C_RST=$'\e[0m'

log()  { echo "${C_OK}[+]${C_RST} $*" | tee -a "$LOG_FILE"; }
warn() { echo "${C_WARN}[!]${C_RST} $*" | tee -a "$LOG_FILE"; }
die()  { echo "${C_ERR}[x]${C_RST} $*" | tee -a "$LOG_FILE" >&2; exit 1; }

trap 'die "Erreur ligne $LINENO (commande : $BASH_COMMAND)"' ERR

require_root() { [[ $EUID -eq 0 ]] || die "À lancer en root (sudo)."; }

apt_install() {
  DEBIAN_FRONTEND=noninteractive apt-get install -y -q "$@" >>"$LOG_FILE" 2>&1
}

gen_pass() { openssl rand -base64 24 | tr -d '/+=' | cut -c1-24; }

# Lit une variable secrète ; la génère et la stocke (chmod 600) si vide.
ensure_secret() {
  local name="$1"
  if [[ -z "${!name:-}" ]]; then
    local value; value="$(gen_pass)"
    printf -v "$name" '%s' "$value"
    touch "$SECRETS_FILE"; chmod 600 "$SECRETS_FILE"
    grep -q "^${name}=" "$SECRETS_FILE" || echo "${name}='${value}'" >>"$SECRETS_FILE"
    log "Secret ${name} généré (stocké dans ${SECRETS_FILE})"
  fi
}

# Copie un template en remplaçant les {{VARIABLES}} par leur valeur
render() {
  local src="$1" dst="$2" content var
  content="$(cat "$src")"
  for var in $(grep -o '{{[A-Z_]*}}' "$src" | sort -u | tr -d '{}'); do
    content="${content//\{\{${var}\}\}/${!var}}"
  done
  printf '%s\n' "$content" >"$dst"
}
