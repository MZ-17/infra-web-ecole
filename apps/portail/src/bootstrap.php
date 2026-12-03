<?php
declare(strict_types=1);

// ---------------------------------------------------------------------
// Chargement de la configuration et démarrage sécurisé de la session
// ---------------------------------------------------------------------
$CONFIG = require __DIR__ . '/../config/config.php';

session_name('PORTAILSESSID');
session_set_cookie_params([
    'lifetime' => 0,
    'path'     => '/',
    'secure'   => ($_SERVER['HTTPS'] ?? '') === 'on',
    'httponly' => true,
    'samesite' => 'Lax',
]);
session_start();

// Expiration après inactivité
if (isset($_SESSION['derniere_activite']) &&
    time() - $_SESSION['derniere_activite'] > $CONFIG['session_duree']) {
    session_unset();
    session_destroy();
    session_start();
}
$_SESSION['derniere_activite'] = time();

// Journal système (syslog) : lu par Fail2ban pour bloquer le brute force
openlog('portail', LOG_PID, LOG_AUTH);

// ---------------------------------------------------------------------
// Accès base de données (PDO, requêtes préparées => pas d'injection SQL)
// ---------------------------------------------------------------------
function db(): PDO
{
    static $pdo = null;
    global $CONFIG;
    if ($pdo === null) {
        $pdo = new PDO($CONFIG['db']['dsn'], $CONFIG['db']['user'], $CONFIG['db']['pass'], [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
        ]);
    }
    return $pdo;
}

// ---------------------------------------------------------------------
// Utilitaires
// ---------------------------------------------------------------------
function e(?string $s): string
{
    return htmlspecialchars((string) $s, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

function ip_client(): string
{
    return $_SERVER['REMOTE_ADDR'] ?? '0.0.0.0';
}

function rediriger(string $url): never
{
    header('Location: ' . $url);
    exit;
}

function journaliser(string $action, ?string $detail = null): void
{
    $stmt = db()->prepare('INSERT INTO journal (utilisateur_id, action, detail, ip) VALUES (?, ?, ?, ?)');
    $stmt->execute([$_SESSION['uid'] ?? null, $action, $detail, ip_client()]);
}

function flash(?string $msg = null, string $type = 'info'): ?array
{
    if ($msg !== null) {
        $_SESSION['flash'] = ['msg' => $msg, 'type' => $type];
        return null;
    }
    $f = $_SESSION['flash'] ?? null;
    unset($_SESSION['flash']);
    return $f;
}

// ---------------------------------------------------------------------
// Protection CSRF : jeton par session, vérifié sur chaque POST
// ---------------------------------------------------------------------
function csrf_jeton(): string
{
    if (empty($_SESSION['csrf'])) {
        $_SESSION['csrf'] = bin2hex(random_bytes(32));
    }
    return $_SESSION['csrf'];
}

function csrf_champ(): string
{
    return '<input type="hidden" name="csrf" value="' . e(csrf_jeton()) . '">';
}

function csrf_verifier(): void
{
    if (!hash_equals($_SESSION['csrf'] ?? '', $_POST['csrf'] ?? '')) {
        http_response_code(400);
        exit('Jeton de sécurité invalide. Rechargez la page.');
    }
}

// ---------------------------------------------------------------------
// Authentification et rôles
// ---------------------------------------------------------------------
function utilisateur(): ?array
{
    static $u = false;
    if ($u === false) {
        $u = null;
        if (!empty($_SESSION['uid'])) {
            $stmt = db()->prepare('SELECT id, identifiant, nom, prenom, email, role, filiere FROM utilisateurs WHERE id = ?');
            $stmt->execute([$_SESSION['uid']]);
            $u = $stmt->fetch() ?: null;
        }
    }
    return $u;
}

function exiger_connexion(array $roles = []): array
{
    $u = utilisateur();
    if ($u === null) {
        rediriger('/login.php');
    }
    if ($roles && !in_array($u['role'], $roles, true)) {
        http_response_code(403);
        exit('Accès refusé.');
    }
    return $u;
}

require __DIR__ . '/layout.php';
