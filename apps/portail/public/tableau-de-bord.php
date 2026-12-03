<?php
declare(strict_types=1);
require __DIR__ . '/../src/bootstrap.php';
$u = exiger_connexion();

$nbDocs = db()->prepare('SELECT COUNT(*) FROM documents WHERE proprietaire_id = ?');
$nbDocs->execute([$u['id']]);

entete('Bonjour ' . $u['prenom']);
?>
<div class="grille">
  <section class="carte">
    <h2>Mon profil</h2>
    <dl>
      <dt>Identifiant</dt><dd><?= e($u['identifiant']) ?></dd>
      <dt>Nom</dt><dd><?= e($u['prenom'] . ' ' . $u['nom']) ?></dd>
      <dt>E-mail</dt><dd><?= e($u['email']) ?></dd>
      <dt>Rôle</dt><dd><?= e($u['role']) ?></dd>
      <?php if ($u['filiere']): ?><dt>Filière</dt><dd><?= e($u['filiere']) ?></dd><?php endif; ?>
    </dl>
  </section>
  <?php if ($u['role'] === 'etudiant'):
      $moy = db()->prepare('SELECT ROUND(SUM(n.valeur * m.coefficient) / SUM(m.coefficient), 2) AS moyenne, COUNT(*) AS nb
                            FROM notes n JOIN matieres m ON m.id = n.matiere_id
                            WHERE n.etudiant_id = ? AND n.publiee = 1');
      $moy->execute([$u['id']]);
      $r = $moy->fetch(); ?>
  <section class="carte">
    <h2>Mes résultats</h2>
    <p class="chiffre"><?= $r['nb'] ? e((string) $r['moyenne']) . ' / 20' : '—' ?></p>
    <p><?= (int) $r['nb'] ?> note(s) publiée(s) · <a href="/notes.php">voir le détail</a></p>
  </section>
  <?php endif; ?>
  <section class="carte">
    <h2>Mes documents</h2>
    <p class="chiffre"><?= (int) $nbDocs->fetchColumn() ?></p>
    <p><a href="/documents.php">Déposer ou consulter</a></p>
  </section>
</div>
<?php pied();
