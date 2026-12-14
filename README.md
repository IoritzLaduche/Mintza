# Mintza

Application iOS d’apprentissage du basque, API PHP et scripts MariaDB.

- `Mintza/` : application iOS ; ouvrir `Mintza/Mintza.xcodeproj` dans Xcode.
- `serveur/` : API PHP, exemple de configuration et tests. Voir [les instructions du serveur](serveur/LISEZMOI.md).
- `database/` : schéma SQL et leçons/exercices. Voir [les instructions SQL](database/README.md).
- [Configurer la connexion Google](CONNEXION_GOOGLE.md) : clients OAuth, HTTPS, migration SQL et essais.

## Architecture de l’application

L’application suit MVVM : vues SwiftUI, ViewModels observables, modèles et règles métier, services de stockage et de réseau. Voir [le guide de l’architecture](ARCHITECTURE_MVVM.md).

Vérifications métier et ViewModels sur macOS : `bash Tests/verifier-mvvm.sh`.

## Vérifier le backend localement

PHP 8.1 ou supérieur :

```bash
php serveur/tests/verifier.php
MINTZA_MODE=demonstration php -S 127.0.0.1:8000 -t serveur/public
```

Exemple : `http://127.0.0.1:8000/index.php?route=lecons`.
En mode `bdd`, configurer la connexion MariaDB dans `/etc/mintza/base_de_donnees.php` ou définir `MINTZA_CONFIGURATION_BDD` vers un fichier de configuration local.

Le dépôt contient le code et les scripts SQL. Il ne synchronise pas automatiquement les données MariaDB ni le déploiement sur la VM. Les identifiants SQL ne doivent pas être ajoutés à Git.

## Leçons et positionnement

Le catalogue comprend 5 leçons par niveau (A1–C2), soit 30 leçons et 204 exercices publiés. Les anciennes leçons de découverte sont archivées. Les nouveaux comptes passent un test adaptatif de 4 à 48 questions, tirées dans une banque indépendante de 72 items. Le palier étayé à l’écrit est distingué du niveau de départ conseillé. La tentative interrompue se reprend sur le même appareil. Le résultat indicatif est synchronisé avec le compte et reste réévaluable depuis le profil ; les brouillons sont locaux. Voir [les règles, sources CECRL/HEOC et limites du positionnement](POSITIONNEMENT.md). Voir [les données et la migration](database/README.md).

La base prépare aussi 30 exercices « écouter puis répéter » pour A1, A2 et B1. Ils restent non publiés jusqu’à la création des audios et de l’interface. Voir [le contrat et la migration orale](database/REPETITION_ORALE.md).

L’entraînement iOS « Écouter puis répéter » est disponible depuis les leçons A1, A2 et B1, avec deux phrases par leçon et une transcription HiTZ sur la VM. Les 30 références ont été autorisées par l’utilisateur. Voir [les détails du parcours oral](serveur/VOCAL_IOS.md).

## Comptes et synchronisation

La connexion classique et Google utilisent désormais un compte serveur commun. Voir [le fonctionnement, les tests et la réinitialisation](COMPTES_SYNCHRONISATION.md). Les progrès sont conservés localement en attente puis synchronisés en HTTPS.
