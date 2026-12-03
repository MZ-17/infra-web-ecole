<?php
declare(strict_types=1);

function entete(string $titre): void
{
    global $CONFIG;
    $u = utilisateur();
    $flash = flash();
    ?>
<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title><?= e($titre) ?> · Portail <?= e($CONFIG['nom_etablissement']) ?></title>
  <link rel="stylesheet" href="/assets/style.css">
</head>
<body>
<header class="barre">
  <a class="logo" href="/">Portail <?= e($CONFIG['nom_etablissement']) ?></a>
  <?php if ($u): ?>
  <nav>
    <a href="/tableau-de-bord.php">Accueil</a>
    <?php if ($u['role'] === 'etudiant'): ?>
      <a href="/notes.php">Mes notes</a>
    <?php else: ?>
      <a href="/saisie-notes.php">Saisie des notes</a>
    <?php endif; ?>
    <a href="/documents.php">Documents</a>
    <form method="post" action="/logout.php" class="inline">
      <?= csrf_champ() ?>
      <button class="lien" type="submit">Déconnexion (<?= e($u['prenom']) ?>)</button>
    </form>
  </nav>
  <?php endif; ?>
</header>
<main>
  <?php if ($flash): ?>
    <p class="flash flash-<?= e($flash['type']) ?>"><?= e($flash['msg']) ?></p>
  <?php endif; ?>
  <h1><?= e($titre) ?></h1>
<?php
}

function pied(): void
{
    ?>
</main>
<footer>Service informatique · <?= date('Y') ?></footer>
</body>
</html>
<?php
}
