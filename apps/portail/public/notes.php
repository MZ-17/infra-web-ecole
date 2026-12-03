<?php
declare(strict_types=1);
require __DIR__ . '/../src/bootstrap.php';
$u = exiger_connexion(['etudiant']);

$stmt = db()->prepare('SELECT m.code, m.intitule, m.coefficient, n.libelle, n.valeur, n.semestre, n.saisie_le
                       FROM notes n JOIN matieres m ON m.id = n.matiere_id
                       WHERE n.etudiant_id = ? AND n.publiee = 1
                       ORDER BY n.semestre, m.code, n.saisie_le');
$stmt->execute([$u['id']]);
$notes = $stmt->fetchAll();

entete('Mes notes');
if (!$notes): ?>
  <p class="carte">Aucune note publiée pour le moment.</p>
<?php else: ?>
<table>
  <thead><tr><th>Sem.</th><th>Matière</th><th>Coef.</th><th>Épreuve</th><th>Note</th><th>Publiée le</th></tr></thead>
  <tbody>
  <?php foreach ($notes as $n): ?>
    <tr>
      <td><?= (int) $n['semestre'] ?></td>
      <td><?= e($n['code'] . ' — ' . $n['intitule']) ?></td>
      <td><?= e((string) $n['coefficient']) ?></td>
      <td><?= e($n['libelle']) ?></td>
      <td class="<?= $n['valeur'] < 10 ? 'ko' : 'ok' ?>"><?= e(number_format((float) $n['valeur'], 2, ',', ' ')) ?></td>
      <td><?= e(date('d/m/Y', strtotime($n['saisie_le']))) ?></td>
    </tr>
  <?php endforeach; ?>
  </tbody>
</table>
<?php endif;
pied();
