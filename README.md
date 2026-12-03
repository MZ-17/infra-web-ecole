# Kit d'infrastructure web — édition Debian 13 (installation directe, sans VM)

Même infrastructure que le kit d'origine (Nginx, MariaDB, PHP, 4 sites HTTPS, Fail2ban, Netdata,
sauvegardes, sonde, portail étudiant), adaptée pour s'installer **sur ton Debian 13**.

| Site | Rôle |
|---|---|
| `https://www.ecole.local` | site vitrine (WordPress + cache FastCGI) |
| `https://portail.ecole.local` | portail étudiant (PHP + MariaDB) |
| `https://docs.ecole.local` | espace documents (authentification HTTP) |
| `https://supervision.ecole.local` | Netdata derrière proxy inverse |

## Ce qui change par rapport à une VM (`MODE_HOTE="oui"`)

| Élément | VM / serveur | Ton Debian |
|---|---|---|
| Hostname, fuseau, `full-upgrade`, MAJ auto, reboot auto | modifiés | **non touchés** |
| Réseau | IP fixe (netplan) | aucun changement ; sites → `127.0.0.1` dans `/etc/hosts` |
| SSH | clés seules, port ouvert | écoute **seulement en local**, root interdit, chroot SFTP |
| Compte root | verrouillé | **non touché** |
| sysctl | durcissement complet | uniquement 3 réglages de performance |
| Pare-feu UFW | reset puis 22/80/443 | règles **ajoutées** sans reset (`PARE_FEU="non"` pour l'éviter) |
| Fail2ban | action UFW | action **nftables** (UFW laisse passer tout `lo`, le ban serait invisible) |
| PHP | 8.3 | **8.4** |
| Scénario S2 (disque plein) | remplit `/` | remplit un **disque de démo de 300 Mo** (jamais ton vrai disque) |
| Mémoire MariaDB | 1 Go | 256 Mo (`INNODB_POOL`) |

## Installation

```bash
# 0) Recommandé : un snapshot (Timeshift) avant, au cas où.
# 1) Dézipper et entrer dans le dossier
unzip infra-web-ecole-debian.zip && cd infra-web-ecole-debian
# 2) (facultatif) relire config.env — rien d'obligatoire en mode hôte
# 3) Lancer (≈ 10 min, la question de confirmation demande « oui »)
sudo ./installer-tout.sh
# 4) Importer l'autorité de certification dans tes navigateurs (SANS sudo)
./outils/importer-ca-navigateur.sh
# 5) Fermer puis rouvrir ta session (prise en compte du groupe webadmins)
```

L'étape `00-verifier-hote.sh` refuse de continuer si les ports 80/443/8089 sont pris, si Apache est actif,
si MySQL est installé, ou s'il manque de l'espace. Corrige puis relance : chaque étape est rejouable.

## Vérifier

```bash
sudo ./tests/verifier-infra.sh        # recette OK/KO — à coller dans le rapport de tests
```

Identifiants : `/root/.infra-secrets.env` (WordPress `webmaster`, htpasswd), `/root/portail-comptes-demo.txt`
(portail), `/root/sftp-comptes.txt` (SFTP). Test SFTP : `sftp redacteur@www.ecole.local`.

## Démonstration (partie E)

Voir `scenarios/README.md`. En mode hôte : S1 et S3 sont identiques ; **S2** utilise le disque de démo ;
**S4** attaque depuis l'adresse `10.99.99.1` (Fail2ban ignore `127.0.0.1`) ; **S5** : l'IP `127.0.0.1` n'est pas
limitée en débit, donc le test de charge mesure le serveur sans être bridé (pour montrer les réponses 429, lance
`ab -B 10.99.99.1 ...` après `sudo ip addr add 10.99.99.1/32 dev lo`).

## Retirer le kit

```bash
sudo ./outils/desinstaller.sh              # sites, bases, cron, AC, hosts
sudo ./outils/desinstaller.sh --paquets    # + purge des paquets installés
```

## Passage en production (VPS + vrai domaine)

`MODE_HOTE="non"`, `NET_IFACE=""`, `DOMAIN="mon-ecole.fr"`, `TLS_MODE="letsencrypt"`, `ADMIN_PUBKEY="ssh-ed25519 …"`,
DNS A de `www`, `portail`, `docs`, `supervision` vers l'IP publique avant l'étape 06. Les scripts sont écrits pour
Debian 13 / Nginx 1.26 (`http2 on;`) : sur Ubuntu 24.04 (Nginx 1.24), reviens à `listen 443 ssl http2;`.

## Limites connues (honnêtes)

- Conçu et relu pour Debian 13, mais **pas exécuté de bout en bout sur une vraie machine Debian 13** par moi :
  les premiers essais sont les tiens. En cas d'erreur, le journal est `/var/log/infra-install.log`.
- Cron ne tourne que PC allumé : sauvegarde à 02h30 et rapport à 07h15 peuvent être manqués.
- Alertes par mail : il faut un relais SMTP ; sinon lire `/var/log/infra-sonde.log` et `journalctl -t sonde`.
- Netdata : paquet Debian si disponible, sinon script officiel `kickstart.sh` (accès internet requis).
