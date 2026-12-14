-- Comptes centralisés, sessions communes et synchronisation idempotente.
-- Les comptes historiques sont supprimés séparément, uniquement par le déploiement autorisé.
USE mintza_maquette;
ALTER TABLE Utilisateur
 ADD COLUMN IF NOT EXISTS emailNormalise VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NULL,
 ADD COLUMN IF NOT EXISTS motDePasseHash VARCHAR(255) NULL,
 ADD COLUMN IF NOT EXISTS prenom VARCHAR(100) NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS nom VARCHAR(100) NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS objectif INT NOT NULL DEFAULT 1;
CREATE UNIQUE INDEX IF NOT EXISTS uq_utilisateur_email_normalise ON Utilisateur(emailNormalise);
CREATE TABLE IF NOT EXISTS EtatUtilisateur (
 idUtilisateur INT UNSIGNED PRIMARY KEY,
 revision BIGINT UNSIGNED NOT NULL DEFAULT 0,
 revisionProfil BIGINT UNSIGNED NOT NULL DEFAULT 0,
 revisionPositionnement BIGINT UNSIGNED NOT NULL DEFAULT 0,
 donnees JSON NOT NULL,
 FOREIGN KEY (idUtilisateur) REFERENCES Utilisateur(idUtilisateur) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS OperationUtilisateur (
 idUtilisateur INT UNSIGNED NOT NULL,
 identifiant CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 empreinte CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 creation BIGINT NOT NULL,
 PRIMARY KEY (idUtilisateur,identifiant),
 FOREIGN KEY (idUtilisateur) REFERENCES Utilisateur(idUtilisateur) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS LimiteCompte (
 empreinte CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 creation BIGINT NOT NULL,
 INDEX ix_limite_compte (empreinte,creation)
) ENGINE=InnoDB;
ALTER TABLE Lecon ADD COLUMN IF NOT EXISTS versionContenu INT UNSIGNED NOT NULL DEFAULT 1;

CREATE UNIQUE INDEX IF NOT EXISTS uq_identite_utilisateur_fournisseur ON IdentiteConnexion(idUtilisateur,fournisseur);
ALTER TABLE SessionConnexion
 ADD COLUMN IF NOT EXISTS creation BIGINT NOT NULL DEFAULT 0,
 ADD COLUMN IF NOT EXISTS methode VARCHAR(16) NOT NULL DEFAULT 'classique';
