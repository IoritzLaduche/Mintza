<?php
declare(strict_types=1);
function baseTestComptes(): PDO {
 $b=new PDO('sqlite::memory:',null,null,[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC]);
 $b->exec("PRAGMA foreign_keys=ON;
 CREATE TABLE Utilisateur(idUtilisateur INTEGER PRIMARY KEY AUTOINCREMENT,pseudo TEXT,email TEXT,emailNormalise TEXT UNIQUE,motDePasseHash TEXT,prenom TEXT NOT NULL DEFAULT '',nom TEXT NOT NULL DEFAULT '',objectif INTEGER DEFAULT 1,roleUtilisateur TEXT DEFAULT 'apprenant',niveauUtilisateur TEXT DEFAULT 'A1',xp INTEGER DEFAULT 0);
 CREATE TABLE IdentiteConnexion(fournisseur TEXT,sujet TEXT,idUtilisateur INTEGER,PRIMARY KEY(fournisseur,sujet),FOREIGN KEY(idUtilisateur) REFERENCES Utilisateur(idUtilisateur));
 CREATE TABLE SessionConnexion(empreinte TEXT PRIMARY KEY,idUtilisateur INTEGER,expiration INTEGER,creation INTEGER DEFAULT 0,methode TEXT DEFAULT 'classique');
 CREATE TABLE DefiConnexion(identifiant TEXT PRIMARY KEY,fournisseur TEXT,nonce TEXT,adresse TEXT,creation INTEGER,expiration INTEGER);
 CREATE TABLE EtatUtilisateur(idUtilisateur INTEGER PRIMARY KEY,revision INTEGER DEFAULT 0,revisionProfil INTEGER DEFAULT 0,revisionPositionnement INTEGER DEFAULT 0,donnees TEXT);
 CREATE TABLE OperationUtilisateur(idUtilisateur INTEGER,identifiant TEXT,empreinte TEXT,creation INTEGER,PRIMARY KEY(idUtilisateur,identifiant));
 CREATE TABLE LimiteCompte(empreinte TEXT,creation INTEGER);
 CREATE TABLE Lecon(idLecon INTEGER PRIMARY KEY,archivee INTEGER DEFAULT 0,versionContenu INTEGER DEFAULT 1);
 CREATE TABLE Exercice(idExo INTEGER PRIMARY KEY,idLecon INTEGER,publie INTEGER DEFAULT 1,typeExo TEXT DEFAULT 'qcm');
 CREATE TABLE Progression(idUtilisateur INTEGER,idLecon INTEGER,meilleurScore INTEGER,terminee INTEGER,PRIMARY KEY(idUtilisateur,idLecon));
 INSERT INTO Lecon(idLecon) VALUES(1001);
 INSERT INTO Exercice(idExo,idLecon) VALUES(1,1001),(2,1001),(3,1001);");return $b;
}
