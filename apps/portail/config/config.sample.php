<?php
// Copié vers config.php par 08-deploiement.sh (droits 640 root:site-portail)
return [
    'nom_etablissement' => 'Établissement',
    'db' => [
        'dsn'  => 'mysql:unix_socket=/run/mysqld/mysqld.sock;dbname={{DB_PORTAIL_NAME}};charset=utf8mb4',
        'user' => '{{DB_PORTAIL_USER}}',
        'pass' => '{{DB_PORTAIL_PASS}}',
    ],
    'stockage'        => __DIR__ . '/../storage/uploads',
    'taille_max'      => 10 * 1024 * 1024,             // 10 Mo
    'mimes_autorises' => [
        'application/pdf' => 'pdf',
        'image/jpeg'      => 'jpg',
        'image/png'       => 'png',
    ],
    'max_echecs'      => 5,                            // tentatives avant blocage
    'duree_blocage'   => 15,                           // minutes
    'session_duree'   => 1800,                         // 30 min d'inactivité
];
