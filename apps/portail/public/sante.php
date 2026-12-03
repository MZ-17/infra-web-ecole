<?php
// Point de contrôle pour la supervision (Uptime Kuma / Netdata / check_sites.sh)
declare(strict_types=1);
header('Content-Type: application/json');
header('Cache-Control: no-store');
$etat = ['statut' => 'ok', 'db' => 'ok', 'heure' => date('c')];
try {
    $cfg = require __DIR__ . '/../config/config.php';
    $pdo = new PDO($cfg['db']['dsn'], $cfg['db']['user'], $cfg['db']['pass'], [PDO::ATTR_TIMEOUT => 3]);
    $pdo->query('SELECT 1');
} catch (Throwable $t) {
    $etat['statut'] = 'degrade';
    $etat['db'] = 'injoignable';
    http_response_code(503);
}
echo json_encode($etat);
