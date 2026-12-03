-- Schéma du portail étudiant (MariaDB 10.11+)
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS utilisateurs (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  identifiant   VARCHAR(32)  NOT NULL UNIQUE,          -- matricule ou login
  nom           VARCHAR(80)  NOT NULL,
  prenom        VARCHAR(80)  NOT NULL,
  email         VARCHAR(160) NOT NULL UNIQUE,
  mot_de_passe  VARCHAR(255) NOT NULL,                 -- hash bcrypt/argon2
  role          ENUM('etudiant','enseignant','admin') NOT NULL DEFAULT 'etudiant',
  filiere       VARCHAR(80)  NULL,
  echecs_connexion TINYINT UNSIGNED NOT NULL DEFAULT 0,
  bloque_jusqua DATETIME NULL,
  derniere_connexion DATETIME NULL,
  cree_le       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS matieres (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code        VARCHAR(16) NOT NULL UNIQUE,
  intitule    VARCHAR(120) NOT NULL,
  coefficient DECIMAL(3,1) NOT NULL DEFAULT 1.0,
  enseignant_id INT UNSIGNED NULL,
  FOREIGN KEY (enseignant_id) REFERENCES utilisateurs(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS notes (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  etudiant_id INT UNSIGNED NOT NULL,
  matiere_id  INT UNSIGNED NOT NULL,
  libelle     VARCHAR(80) NOT NULL,                    -- ex: "Examen final"
  valeur      DECIMAL(4,2) NOT NULL CHECK (valeur BETWEEN 0 AND 20),
  semestre    TINYINT UNSIGNED NOT NULL DEFAULT 1,
  publiee     TINYINT(1) NOT NULL DEFAULT 0,           -- visible par l'étudiant ?
  saisie_le   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (etudiant_id) REFERENCES utilisateurs(id) ON DELETE CASCADE,
  FOREIGN KEY (matiere_id)  REFERENCES matieres(id)     ON DELETE CASCADE,
  INDEX idx_notes_etudiant (etudiant_id, publiee)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS documents (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  proprietaire_id INT UNSIGNED NOT NULL,
  nom_original VARCHAR(200) NOT NULL,
  nom_stockage CHAR(64) NOT NULL UNIQUE,               -- nom aléatoire sur disque
  type_mime    VARCHAR(100) NOT NULL,
  taille       INT UNSIGNED NOT NULL,
  categorie    ENUM('inscription','releve','devoir','autre') NOT NULL DEFAULT 'autre',
  depose_le    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (proprietaire_id) REFERENCES utilisateurs(id) ON DELETE CASCADE,
  INDEX idx_docs_proprio (proprietaire_id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS journal (
  id         BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  utilisateur_id INT UNSIGNED NULL,
  action     VARCHAR(40) NOT NULL,
  detail     VARCHAR(255) NULL,
  ip         VARCHAR(45) NOT NULL,
  le         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_journal_le (le)
) ENGINE=InnoDB;
