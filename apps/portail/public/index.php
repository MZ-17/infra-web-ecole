<?php
declare(strict_types=1);
require __DIR__ . '/../src/bootstrap.php';
rediriger(utilisateur() ? '/tableau-de-bord.php' : '/login.php');
