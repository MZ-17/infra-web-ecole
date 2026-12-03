<?php
declare(strict_types=1);
require __DIR__ . '/../src/bootstrap.php';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verifier();
    if (utilisateur()) {
        journaliser('deconnexion');
    }
    $_SESSION = [];
    session_destroy();
}
rediriger('/login.php');
