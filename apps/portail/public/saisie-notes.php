<?php
declare(strict_types=1);
require __DIR__ . '/../src/bootstrap.php';
$u = exiger_connexion(['enseignant', 'admin']);

// Matières que l'utilisateur peut noter (admin : toutes)
$sqlMat = $u['role'] === 'admin'
    ? 'SELECT id, code, intitule FROM matieres ORDER BY code'
    : 'SELECT id, code, intitule FROM matieres WHERE enseignant_id = ? ORDER BY code';
$st = db()->prepare($sqlMat);
$st->execute($u['role'] === 'admin' ? [] : [$u['id']]);
$matieres = $st->fetchAll();
$idsAutorises = array_map('intval', array_column($matieres, 'id'));

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verifier();
    $action = $_POST['action'] ?? '';
    if ($action === 'ajouter') {
        $matiere = (int) ($_POST['matiere_id'] ?? 0);
        $etudiant = (int) ($_POST['etudiant_id'] ?? 0);
        $valeur = filter_var(str_replace(',', '.', (string) ($_POST['valeur'] ?? '')), FILTER_VALIDATE_FLOAT);
        $libelle = trim((string) ($_POST['libelle'] ?? ''));
        $semestre = (int) ($_POST['semestre'] ?? 1);
        $estEtudiant = db()->prepare("SELECT 1 FROM utilisateurs WHERE id = ? AND role = 'etudiant'");
        $estEtudiant->execute([$etudiant]);
        if (!$estEtudiant->fetchColumn() || !in_array($matiere, $idsAutorises, true) || $valeur === false || $valeur < 0 || $valeur > 20
            || $libelle === '' || mb_strlen($libelle) > 80 || !in_array($semestre, [1, 2], true)) {
            flash('Saisie invalide.', 'erreur');
        } else {
            db()->prepare('INSERT INTO notes (etudiant_id, matiere_id, libelle, valeur, semestre) VALUES (?, ?, ?, ?, ?)')
                ->execute([$etudiant, $matiere, $libelle, $valeur, $semestre]);
            journaliser('note_saisie', "etudiant=$etudiant matiere=$matiere");
            flash('Note enregistrée (non publiée).', 'succes');
        }
    } elseif ($action === 'publier' && $idsAutorises) {
        $matiere = (int) ($_POST['matiere_id'] ?? 0);
        if (in_array($matiere, $idsAutorises, true)) {
            $n = db()->prepare('UPDATE notes SET publiee = 1 WHERE matiere_id = ? AND publiee = 0');
            $n->execute([$matiere]);
            journaliser('notes_publiees', "matiere=$matiere nb=" . $n->rowCount());
            flash($n->rowCount() . ' note(s) publiée(s).', 'succes');
        }
    }
    rediriger('/saisie-notes.php');
}

$etudiants = db()->query("SELECT id, identifiant, nom, prenom FROM utilisateurs WHERE role = 'etudiant' ORDER BY nom, prenom")->fetchAll();
$recentes = [];
if ($idsAutorises) {
    $in = implode(',', array_fill(0, count($idsAutorises), '?'));
    $st = db()->prepare("SELECT n.*, m.code, u.nom, u.prenom FROM notes n
                         JOIN matieres m ON m.id = n.matiere_id JOIN utilisateurs u ON u.id = n.etudiant_id
                         WHERE n.matiere_id IN ($in) ORDER BY n.saisie_le DESC LIMIT 30");
    $st->execute($idsAutorises);
    $recentes = $st->fetchAll();
}

entete('Saisie des notes');
if (!$matieres): ?>
  <p class="carte">Aucune matière ne vous est attribuée.</p>
<?php else: ?>
<div class="grille">
<form method="post" class="carte">
  <h2>Nouvelle note</h2>
  <?= csrf_champ() ?><input type="hidden" name="action" value="ajouter">
  <label>Matière <select name="matiere_id" required>
    <?php foreach ($matieres as $m): ?><option value="<?= (int) $m['id'] ?>"><?= e($m['code'] . ' — ' . $m['intitule']) ?></option><?php endforeach; ?>
  </select></label>
  <label>Étudiant <select name="etudiant_id" required>
    <?php foreach ($etudiants as $et): ?><option value="<?= (int) $et['id'] ?>"><?= e($et['nom'] . ' ' . $et['prenom'] . ' (' . $et['identifiant'] . ')') ?></option><?php endforeach; ?>
  </select></label>
  <label>Épreuve <input name="libelle" maxlength="80" required placeholder="Examen final"></label>
  <label>Note /20 <input name="valeur" inputmode="decimal" required pattern="\d{1,2}([.,]\d{1,2})?"></label>
  <label>Semestre <select name="semestre"><option>1</option><option>2</option></select></label>
  <button type="submit">Enregistrer</button>
</form>
<form method="post" class="carte">
  <h2>Publier les résultats</h2>
  <p>Rend visibles d'un coup toutes les notes non publiées d'une matière.</p>
  <?= csrf_champ() ?><input type="hidden" name="action" value="publier">
  <label>Matière <select name="matiere_id">
    <?php foreach ($matieres as $m): ?><option value="<?= (int) $m['id'] ?>"><?= e($m['code']) ?></option><?php endforeach; ?>
  </select></label>
  <button type="submit">Publier</button>
</form>
</div>
<h2>Dernières saisies</h2>
<table>
  <thead><tr><th>Matière</th><th>Étudiant</th><th>Épreuve</th><th>Note</th><th>Statut</th></tr></thead>
  <tbody>
  <?php foreach ($recentes as $r): ?>
    <tr><td><?= e($r['code']) ?></td><td><?= e($r['nom'] . ' ' . $r['prenom']) ?></td><td><?= e($r['libelle']) ?></td>
        <td><?= e((string) $r['valeur']) ?></td><td><?= $r['publiee'] ? 'publiée' : 'brouillon' ?></td></tr>
  <?php endforeach; ?>
  </tbody>
</table>
<?php endif;
pied();
