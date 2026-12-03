<?php
declare(strict_types=1);
require __DIR__ . '/../src/bootstrap.php';

if (utilisateur()) {
    rediriger('/tableau-de-bord.php');
}

$erreur = null;
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verifier();
    $identifiant = trim((string) ($_POST['identifiant'] ?? ''));
    $mdp = (string) ($_POST['mot_de_passe'] ?? '');

    $stmt = db()->prepare('SELECT * FROM utilisateurs WHERE identifiant = ? OR email = ?');
    $stmt->execute([$identifiant, $identifiant]);
    $u = $stmt->fetch();

    $bloque = $u && $u['bloque_jusqua'] && strtotime($u['bloque_jusqua']) > time();

    if ($u && !$bloque && password_verify($mdp, $u['mot_de_passe'])) {
        session_regenerate_id(true);           // contre la fixation de session
        $_SESSION['uid'] = (int) $u['id'];
        db()->prepare('UPDATE utilisateurs SET echecs_connexion = 0, bloque_jusqua = NULL, derniere_connexion = NOW() WHERE id = ?')
            ->execute([$u['id']]);
        if (password_needs_rehash($u['mot_de_passe'], PASSWORD_DEFAULT)) {
            db()->prepare('UPDATE utilisateurs SET mot_de_passe = ? WHERE id = ?')
                ->execute([password_hash($mdp, PASSWORD_DEFAULT), $u['id']]);
        }
        journaliser('connexion');
        syslog(LOG_INFO, sprintf('Connexion reussie user=%s ip=%s', $u['identifiant'], ip_client()));
        rediriger('/tableau-de-bord.php');
    }

    // Échec : message volontairement générique (pas d'énumération de comptes)
    syslog(LOG_WARNING, sprintf('Echec de connexion user=%s ip=%s', preg_replace('/[^\w.@-]/', '?', $identifiant), ip_client()));
    if ($u && !$bloque) {
        $echecs = (int) $u['echecs_connexion'] + 1;
        if ($echecs >= $CONFIG['max_echecs']) {
            db()->prepare('UPDATE utilisateurs SET echecs_connexion = 0, bloque_jusqua = DATE_ADD(NOW(), INTERVAL ? MINUTE) WHERE id = ?')
                ->execute([$CONFIG['duree_blocage'], $u['id']]);
            syslog(LOG_WARNING, sprintf('Compte bloque user=%s ip=%s', $u['identifiant'], ip_client()));
        } else {
            db()->prepare('UPDATE utilisateurs SET echecs_connexion = ? WHERE id = ?')->execute([$echecs, $u['id']]);
        }
    }
    usleep(random_int(200000, 500000));        // ralentit les attaques automatisées
    $erreur = 'Identifiant ou mot de passe incorrect (ou compte temporairement bloqué).';
}

entete('Connexion');
?>
<form method="post" class="carte etroite">
  <?= csrf_champ() ?>
  <?php if ($erreur): ?><p class="flash flash-erreur"><?= e($erreur) ?></p><?php endif; ?>
  <label>Matricule ou e-mail
    <input name="identifiant" required autocomplete="username" autofocus value="<?= e($_POST['identifiant'] ?? '') ?>">
  </label>
  <label>Mot de passe
    <input type="password" name="mot_de_passe" required autocomplete="current-password">
  </label>
  <button type="submit">Se connecter</button>
</form>
<?php pied();
