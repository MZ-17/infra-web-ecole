<?php
declare(strict_types=1);
require __DIR__ . '/../src/bootstrap.php';
$u = exiger_connexion();

$id = (int) ($_GET['id'] ?? 0);
// Contrôle d'accès : propriétaire uniquement (admin : tous)
$sql = $u['role'] === 'admin'
    ? 'SELECT * FROM documents WHERE id = ?'
    : 'SELECT * FROM documents WHERE id = ? AND proprietaire_id = ?';
$st = db()->prepare($sql);
$st->execute($u['role'] === 'admin' ? [$id] : [$id, $u['id']]);
$doc = $st->fetch();

$chemin = $doc ? $CONFIG['stockage'] . '/' . $doc['nom_stockage'] : null;
if (!$doc || !is_file($chemin)) {
    http_response_code(404);
    exit('Document introuvable.');
}
header('Content-Type: ' . $doc['type_mime']);
header('Content-Length: ' . filesize($chemin));
$ascii = preg_replace('/[^A-Za-z0-9._-]/', '_', $doc['nom_original']);
header('Content-Disposition: attachment; filename="' . $ascii . '"; filename*=UTF-8\'\'' . rawurlencode($doc['nom_original']));
header('X-Content-Type-Options: nosniff');
header('Cache-Control: private, no-store');
readfile($chemin);
