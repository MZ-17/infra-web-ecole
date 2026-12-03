<?php
// Usage (CLI uniquement) : php bin/creer-donnees-demo.php
// Crée des comptes de démonstration et affiche leurs mots de passe une seule fois.
declare(strict_types=1);
if (PHP_SAPI !== 'cli') { exit(1); }
$cfg = require __DIR__ . '/../config/config.php';
$pdo = new PDO($cfg['db']['dsn'], $cfg['db']['user'], $cfg['db']['pass'], [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);

if ((int) $pdo->query('SELECT COUNT(*) FROM utilisateurs')->fetchColumn() > 0) {
    fwrite(STDERR, "Des utilisateurs existent déjà : rien à faire.\n");
    exit(0);
}
$mdp = fn() => substr(strtr(base64_encode(random_bytes(12)), '+/=', 'xyz'), 0, 14);
$comptes = [
    ['admin',     'Admin',   'Service', 'admin@ecole.local',        'admin',      null],
    ['ens.diallo','Diallo',  'Awa',     'a.diallo@ecole.local',     'enseignant', null],
    ['ens.martin','Martin',  'Paul',    'p.martin@ecole.local',     'enseignant', null],
    ['E2026001',  'Nkoulou', 'Brice',   'brice.nkoulou@ecole.local','etudiant',   'Informatique L3'],
    ['E2026002',  'Bernard', 'Léa',     'lea.bernard@ecole.local',  'etudiant',   'Informatique L3'],
    ['E2026003',  'Tran',    'Minh',    'minh.tran@ecole.local',    'etudiant',   'Informatique L3'],
];
$ins = $pdo->prepare('INSERT INTO utilisateurs (identifiant, nom, prenom, email, mot_de_passe, role, filiere) VALUES (?,?,?,?,?,?,?)');
echo "Comptes créés (notez les mots de passe, ils ne seront plus affichés) :\n";
$ids = [];
foreach ($comptes as [$login, $nom, $prenom, $email, $role, $filiere]) {
    $p = $mdp();
    $ins->execute([$login, $nom, $prenom, $email, password_hash($p, PASSWORD_DEFAULT), $role, $filiere]);
    $ids[$login] = (int) $pdo->lastInsertId();
    printf("  %-12s %-11s %s\n", $login, $role, $p);
}
$mat = $pdo->prepare('INSERT INTO matieres (code, intitule, coefficient, enseignant_id) VALUES (?,?,?,?)');
$mat->execute(['ADM301', 'Administration systèmes', 3, $ids['ens.diallo']]);
$m1 = (int) $pdo->lastInsertId();
$mat->execute(['WEB302', 'Développement web', 2, $ids['ens.martin']]);
$m2 = (int) $pdo->lastInsertId();
$mat->execute(['RES303', 'Réseaux', 2, $ids['ens.diallo']]);
$m3 = (int) $pdo->lastInsertId();
$note = $pdo->prepare('INSERT INTO notes (etudiant_id, matiere_id, libelle, valeur, semestre, publiee) VALUES (?,?,?,?,1,1)');
foreach (['E2026001', 'E2026002', 'E2026003'] as $e) {
    foreach ([$m1, $m2, $m3] as $m) {
        $note->execute([$ids[$e], $m, 'Contrôle continu', random_int(80, 180) / 10]);
    }
}
echo "Matières et notes de démonstration ajoutées.\n";
