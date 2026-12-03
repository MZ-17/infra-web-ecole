# Scénarios de panne — soutenance (partie E)

Chaque script **provoque** une panne réaliste. Pendant la démo :
1. lancer le script de panne,
2. montrer la **détection** (Netdata, `/var/log/infra-sonde.log`, mail, Fail2ban),
3. appliquer la **résolution** (automatique ou procédure du guide d'admin),
4. montrer le **retour à la normale**.

| Script | Panne simulée | Détection | Résolution |
|---|---|---|---|
| `s1-arret-web.sh` | Nginx tué brutalement | sonde (≤ 1 min), Netdata | redémarrage automatique par la sonde |
| `s2-disque-plein.sh` | disque de démo (300 Mo, `/srv/demo-disque`) rempli à 96 % | sonde (`grep disque /var/log/infra-sonde.log`), Netdata | `du -xh` pour trouver le fichier, puis `s2-disque-plein.sh nettoyer` |
| `s3-suppression-site.sh` | dossier du portail supprimé | sonde : site KO (HTTP 404/403) | `restauration.sh site portail` |
| `s4-bruteforce-ssh.sh` | 10 connexions SSH ratées (depuis `10.99.99.1` en mode hôte) | `fail2ban-client status sshd`, `journalctl -u ssh` | bannissement automatique (nftables), analyse des logs |
| `s5-pic-connexions.sh` | pic de charge (ab) | Netdata (CPU, req/s, pool FPM) | cache FastCGI, OPcache, réglages pm.max_children |

Mode hôte (Debian sans VM) : tout se lance en `sudo` sur ta machine, y compris s4 et s5.
Après la démo S2 : `sudo ./s2-disque-plein.sh supprimer` retire le disque de démo.
