#!/usr/bin/env bash
# S4 — tentatives répétées de connexion SSH (brute force) puis blocage par Fail2ban.
# Mode hôte (tout sur ta machine) : Fail2ban ignore 127.0.0.1, on attaque donc depuis une
# adresse "attaquante" 10.99.99.1 ajoutée temporairement sur l'interface locale.
# Usage : sudo ./s4-bruteforce-ssh.sh                (attaque locale, mode hôte)
#         ./s4-bruteforce-ssh.sh <ip_serveur> [port] (depuis un autre poste, mode serveur)
set -uo pipefail
IP="${1:-127.0.0.1}"; PORT="${2:-22}"
SRC_OPT=()
ATTAQUANT="(ce poste)"
if [[ "$IP" == "127.0.0.1" ]]; then
  [[ $EUID -eq 0 ]] || { echo "Lance avec sudo (ajout de l'adresse attaquante 10.99.99.1)."; exit 1; }
  ip addr show dev lo | grep -q "10.99.99.1" || ip addr add 10.99.99.1/32 dev lo
  SRC_OPT=(-b 10.99.99.1); ATTAQUANT="10.99.99.1"
fi
ASK="$(mktemp)"; printf '#!/bin/sh\necho motdepassefaux\n' >"$ASK"; chmod +x "$ASK"
for i in $(seq 1 10); do
  printf 'Tentative %2d : ' "$i"
  SSH_ASKPASS="$ASK" SSH_ASKPASS_REQUIRE=force DISPLAY=:0 \
  ssh "${SRC_OPT[@]}" -p "$PORT" -o PreferredAuthentications=password -o PubkeyAuthentication=no \
      -o NumberOfPasswordPrompts=1 -o ConnectTimeout=4 -o StrictHostKeyChecking=no \
      -o UserKnownHostsFile=/dev/null "pirate${i}@${IP}" true 2>&1 </dev/null | tail -1
  sleep 1
done
rm -f "$ASK"
cat <<EOT

À montrer (en root) :
  fail2ban-client status sshd                     # ${ATTAQUANT} dans "Banned IP list"
  journalctl -u ssh --since '-5 min' | grep -E 'Invalid user|Failed|Disconnected'
  grep 'Ban ' /var/log/fail2ban.log | tail
  nft list ruleset | grep -B2 -A6 f2b             # règle de blocage ajoutée par Fail2ban (mode hôte)

Nettoyage après la démo :
  fail2ban-client set sshd unbanip ${ATTAQUANT}
  ip addr del 10.99.99.1/32 dev lo                # mode hôte
EOT
