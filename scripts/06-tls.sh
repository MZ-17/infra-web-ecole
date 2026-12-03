#!/usr/bin/env bash
# 06-tls.sh — certificats HTTPS pour chaque site
#   selfsigned  : création d'une autorité de certification (AC) locale "École"
#                 puis d'un certificat par site, signé par cette AC. Il suffit
#                 d'importer ecole-ca.crt dans les navigateurs du labo.
#   letsencrypt : certbot en mode webroot (domaine public requis)
source "$(dirname "$0")/lib.sh"
require_root

SITES=("$SITE_VITRINE" "$SITE_PORTAIL" "$SITE_DOCS" "$SITE_SUPERVISION")
CA_DIR=/etc/ssl/ecole-ca
mkdir -p /etc/nginx/certs /var/www/letsencrypt

if [[ "$TLS_MODE" == "selfsigned" ]]; then
  if [[ ! -f "$CA_DIR/ecole-ca.key" ]]; then
    log "Création de l'AC locale (validité 10 ans)"
    install -d -m 700 "$CA_DIR"
    openssl genrsa -out "$CA_DIR/ecole-ca.key" 4096 2>/dev/null
    openssl req -x509 -new -nodes -key "$CA_DIR/ecole-ca.key" -sha256 -days 3650 \
      -subj "/C=FR/O=Etablissement - Labo/CN=Ecole Root CA" \
      -addext "nameConstraints=critical,permitted;DNS:${DOMAIN}" \
      -out "$CA_DIR/ecole-ca.crt"
    chmod 600 "$CA_DIR/ecole-ca.key"
  fi
  for site in "${SITES[@]}"; do
    d="/etc/nginx/certs/${site}"; install -d -m 750 "$d"
    log "Certificat pour ${site} (825 jours)"
    openssl genrsa -out "$d/privkey.pem" 2048 2>/dev/null
    openssl req -new -key "$d/privkey.pem" -subj "/C=FR/O=Etablissement/CN=${site}" -out "$d/req.csr"
    printf 'basicConstraints=CA:FALSE\nkeyUsage=digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectAltName=DNS:%s\n' \
      "$site" >"$d/ext.cnf"
    openssl x509 -req -in "$d/req.csr" -CA "$CA_DIR/ecole-ca.crt" -CAkey "$CA_DIR/ecole-ca.key" \
      -CAcreateserial -out "$d/cert.pem" -days 825 -sha256 -extfile "$d/ext.cnf" 2>/dev/null
    cat "$d/cert.pem" "$CA_DIR/ecole-ca.crt" >"$d/fullchain.pem"
    rm -f "$d/req.csr" "$d/ext.cnf"
    chmod 600 "$d/privkey.pem"
  done
  cp "$CA_DIR/ecole-ca.crt" /usr/local/share/ca-certificates/ecole-ca.crt
  update-ca-certificates >/dev/null
  cp "$CA_DIR/ecole-ca.crt" "/home/${ADMIN_USER}/ecole-ca.crt"
  chown "${ADMIN_USER}:" "/home/${ADMIN_USER}/ecole-ca.crt"
  log "AC (limitée à *.${DOMAIN}) à importer dans les navigateurs : /home/${ADMIN_USER}/ecole-ca.crt"

elif [[ "$TLS_MODE" == "letsencrypt" ]]; then
  apt_install certbot
  for site in "${SITES[@]}"; do
    log "Let's Encrypt : ${site}"
    certbot certonly --webroot -w /var/www/letsencrypt -d "$site" \
      --email "$LETSENCRYPT_EMAIL" --agree-tos --non-interactive --keep-until-expiring
    ln -sfn "/etc/letsencrypt/live/${site}" "/etc/nginx/certs/${site}"
  done
  # Renouvellement automatique : timer systemd fourni par le paquet certbot
  install -d /etc/letsencrypt/renewal-hooks/deploy
  printf '#!/bin/sh\nsystemctl reload nginx\n' >/etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh
  chmod +x /etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh
  systemctl enable --now certbot.timer
else
  die "TLS_MODE inconnu : ${TLS_MODE}"
fi

log "06-tls : OK"
