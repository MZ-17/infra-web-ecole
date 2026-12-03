#!/usr/bin/env bash
# 02-reseau.sh — résolution locale des sites (+ IP fixe via netplan en mode serveur Ubuntu)
source "$(dirname "$0")/lib.sh"
require_root

if [[ "$MODE_HOTE" == "oui" ]]; then
  log "Mode hôte : pas d'IP fixe. Les sites pointent vers 127.0.0.1 (ton propre PC)."
  IP_ONLY="127.0.0.1"
else
  if [[ -z "$NET_IFACE" ]]; then
    warn "NET_IFACE vide : configuration réseau laissée telle quelle (VPS/cloud)."
    exit 0
  fi
  ip link show "$NET_IFACE" &>/dev/null || die "Interface ${NET_IFACE} introuvable (voir 'ip -br a')."
  DNS_YAML="$(echo "$NET_DNS" | sed 's/,/, /g')"
  NETPLAN=/etc/netplan/60-infra-static.yaml
  log "IP fixe ${NET_IP_CIDR} sur ${NET_IFACE}"
  cat >"$NETPLAN" <<EOT
# Généré par 02-reseau.sh
network:
  version: 2
  ethernets:
    ${NET_IFACE}:
      dhcp4: false
      addresses: [${NET_IP_CIDR}]
      routes:
        - to: default
          via: ${NET_GATEWAY}
      nameservers:
        search: [${DOMAIN}]
        addresses: [${DNS_YAML}]
EOT
  chmod 600 "$NETPLAN"
  netplan generate
  warn "Application avec 'netplan try' : valide avec ENTRÉE si tu as toujours l'accès."
  netplan try --timeout 120 || die "Config réseau annulée."
  IP_ONLY="${NET_IP_CIDR%/*}"
fi

log "Résolution locale des sites (domaine simulé) dans /etc/hosts"
for h in "$SITE_VITRINE" "$SITE_PORTAIL" "$SITE_DOCS" "$SITE_SUPERVISION"; do
  grep -qE "[[:space:]]${h}\$" /etc/hosts || echo "${IP_ONLY} ${h}   # infra-web-ecole" >>/etc/hosts
done
log "02-reseau : OK"
