<?php
declare(strict_types=1);
require __DIR__ . '/../src/bootstrap.php';
$u = exiger_connexion();

$categories = ['inscription' => "Pièce d'inscription", 'releve' => 'Relevé / attestation', 'devoir' => 'Devoir', 'autre' => 'Autre'];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verifier();
    $f = $_FILES['fichier'] ?? null;
    $cat = $_POST['categorie'] ?? 'autre';
    try {
        if (!$f || $f['error'] !== UPLOAD_ERR_OK) {
            throw new RuntimeException('Envoi échoué (fichier trop gros ou absent).');
        }
        if ($f['size'] > $CONFIG['taille_max']) {
            throw new RuntimeException('Fichier trop volumineux (10 Mo maximum).');
        }
        if (!isset($categories[$cat])) {
            throw new RuntimeException('Catégorie invalide.');
        }
        // Type réel détecté par le contenu (on ne fait PAS confiance au navigateur)
        $mime = (new finfo(FILEINFO_MIME_TYPE))->file($f['tmp_name']);
        if (!isset($CONFIG['mimes_autorises'][$mime])) {
            throw new RuntimeException('Format refusé : seuls PDF, JPEG et PNG sont acceptés.');
        }
        // Nom aléatoire sans extension exécutable, stocké HORS de la racine web
        $nomStockage = bin2hex(random_bytes(32));
        if (!move_uploaded_file($f['tmp_name'], $CONFIG['stockage'] . '/' . $nomStockage)) {
            throw new RuntimeException('Impossible d\'enregistrer le fichier.');
        }
        chmod($CONFIG['stockage'] . '/' . $nomStockage, 0640);
        $nomOriginal = mb_substr(preg_replace('/[^\p{L}\p{N} ._()-]/u', '_', basename($f['name'])), 0, 200);
        db()->prepare('INSERT INTO documents (proprietaire_id, nom_original, nom_stockage, type_mime, taille, categorie) VALUES (?, ?, ?, ?, ?, ?)')
            ->execute([$u['id'], $nomOriginal, $nomStockage, $mime, $f['size'], $cat]);
        journaliser('document_depose', $nomOriginal);
        flash('Document déposé.', 'succes');
    } catch (RuntimeException $ex) {
        flash($ex->getMessage(), 'erreur');
    }
    rediriger('/documents.php');
}

$st = db()->prepare('SELECT id, nom_original, type_mime, taille, categorie, depose_le FROM documents WHERE proprietaire_id = ? ORDER BY depose_le DESC');
$st->execute([$u['id']]);
$docs = $st->fetchAll();

entete('Mes documents');
?>
<form method="post" enctype="multipart/form-data" class="carte">
  <?= csrf_champ() ?>
  <label>Fichier (PDF, JPEG, PNG — 10 Mo max)
    <input type="file" name="fichier" required accept=".pdf,.jpg,.jpeg,.png">
  </label>
  <label>Catégorie <select name="categorie">
    <?php foreach ($categories as $k => $v): ?><option value="<?= e($k) ?>"><?= e($v) ?></option><?php endforeach; ?>
  </select></label>
  <button type="submit">Déposer</button>
</form>
<?php if ($docs): ?>
<table>
  <thead><tr><th>Nom</th><th>Catégorie</th><th>Taille</th><th>Déposé le</th><th></th></tr></thead>
  <tbody>
  <?php foreach ($docs as $d): ?>
    <tr>
      <td><?= e($d['nom_original']) ?></td>
      <td><?= e($categories[$d['categorie']]) ?></td>
      <td><?= e(number_format($d['taille'] / 1024, 0, ',', ' ')) ?> Ko</td>
      <td><?= e(date('d/m/Y H:i', strtotime($d['depose_le']))) ?></td>
      <td><a href="/telecharger.php?id=<?= (int) $d['id'] ?>">Télécharger</a></td>
    </tr>
  <?php endforeach; ?>
  </tbody>
</table>
<?php endif;
pied();
