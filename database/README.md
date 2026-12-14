# Base de données Mintza

Le catalogue complet propose **30 leçons : 5 par niveau de A1 à C2**, et **204 exercices écrits accessibles**. Une migration supplémentaire prépare **30 exercices « écouter puis répéter » A1–B1**, non publiés tant que leurs audios et le client ne sont pas prêts. Les six leçons de découverte des formats sont archivées, pas supprimées.

## Installation neuve

```bash
mariadb -u UTILISATEUR -p < database/01_creer_base.sql
mariadb -u UTILISATEUR -p < database/02_authentification.sql
mariadb -u UTILISATEUR -p < database/exercices_60_a1_c2.sql
mariadb -u UTILISATEUR -p < database/03_contenus_pedagogiques.sql
mariadb -u UTILISATEUR -p < database/04_repetition_orale.sql
```

`exercices_60_a1_c2.sql` est un ancien import unique : ne pas le rejouer sur une base où ses six leçons existent déjà.

## Mise à jour d’une base existante

Sauvegarder la base avec `mariadb-dump --single-transaction` dans un répertoire privé de la VM, puis importer **uniquement** :

```bash
mariadb -u UTILISATEUR -p < database/03_contenus_pedagogiques.sql
```

Déployer ensuite `serveur/sources/acces_donnees/catalogue.php`, qui filtre les leçons archivées. Le schéma doit être migré avant ce fichier PHP.

La migration ajoute `Lecon.archivee` et une clé de contenu unique `Lecon.cleContenu`. Elle masque les titres exacts « Découvrir les exercices A1 » à « Découvrir les exercices C2 ». Les anciennes progressions et les exercices associés restent en base ; les routes publiques renvoient 404 pour ces leçons archivées.

Les 24 leçons nouvelles et leurs 144 exercices sont identifiés par des clés stables. Rejouer cette migration met à jour ces contenus sans créer de doublon ni changer leurs identifiants. Les DDL MariaDB sont additifs et auto-validés ; les insertions et l’archivage sont transactionnels. Aucune table utilisateur, session, favori ou progression n’est vidée.

Contrôle après import :

```sql
SELECT niveauLecon, COUNT(*)
FROM Lecon WHERE archivee = FALSE GROUP BY niveauLecon;

SELECT COUNT(*) FROM Exercice
JOIN Lecon USING (idLecon) WHERE Lecon.archivee = FALSE;
```

Résultat attendu pour la base du projet : 5 leçons par niveau et 204 exercices publiés. Le nombre total d’exercices stockés peut être plus élevé, puisque les anciens exercices de découverte sont conservés.

## Préparer les exercices oraux sur une base déjà à jour

Voir [le contrat, les gardes et l’ordre de déploiement](REPETITION_ORALE.md). Déployer d’abord le lecteur PHP compatible, qui garde les formats inconnus hors du contrat iOS actuel, puis importer uniquement la migration manquante :

    mariadb -u UTILISATEUR -p < database/04_repetition_orale.sql

Les exercices oraux sont des brouillons : les 204 exercices publiés, les comptes et les progressions sont conservés. Une réexécution ne remet pas à zéro les audios ou les corrections déjà validés.

## Sources du contenu et régénération

- `contenus_20261119.json` : 24 leçons originales, chacune avec rappel, exemples et 6 exercices corrigés.
- `catalogue_thematique_initial.json` : les 6 leçons thématiques et 60 exercices de l’import historique.
- `repetition_orale_20261202.json` : 30 brouillons oraux A1–B1, consignes FR/EU, textes et métadonnées audio.
- `outils/generer_repetition_orale.py` : génère et vérifie la migration orale séparément, sans changer les catalogues publiés.
- `outils/generer_contenus.py` : produit le SQL, le catalogue PHP de démonstration et le catalogue local du Canvas.
- `Mintza/Mintza/Ressources/positionnement.json` : 72 questions distinctes du parcours d’apprentissage.

Depuis la racine :

```bash
python3 database/outils/generer_contenus.py
php serveur/tests/verifier.php
bash Tests/verifier-mvvm.sh
```

Le mode démonstration et le Canvas utilisent les mêmes 30 leçons et 204 exercices, sans base distante. La régénération conserve les exemples de commerces existants.

Le contenu est organisé en s’inspirant des objectifs de communication du [HEOC de HABE](https://www.habe.euskadi.eus/helduen-euskalduntzearen-oinarrizko-curriculuma-heoc/webhabe00-edukiak/eu/). Les textes et questions supplémentaires sont originaux ; ils ne sont pas des sujets officiels. Une relecture par un enseignant de basque reste nécessaire pour valider finement la langue et la difficulté, particulièrement en C1–C2. Ces leçons constituent un parcours d’entraînement, pas un cursus complet certifiant les six niveaux.

## Positionnement

Le test s’exécute localement, même sans connexion au serveur. Il tire entre 4 et 48 questions dans une banque indépendante de 72 items. Les paliers progressent de A1 à C2 avec des confirmations ; le palier étayé à l’écrit est distinct du niveau conseillé pour commencer. Voir [les règles, les sources officielles et les limites](../POSITIONNEMENT.md).

Un débutant peut choisir directement A1. Le résultat ne donne ni XP ni leçons validées. Il reste dans le profil JSON de l’appareil, sans synchronisation avec Utilisateur.niveauUtilisateur. Aucune migration SQL n’est nécessaire pour ce changement.

Le test est proposé aux nouveaux comptes locaux et à la première création du profil local Google. Les réponses validées sont conservées dans un brouillon, reprenable sur le même appareil ; le résultat final efface ce brouillon. Les anciennes sauvegardes restent lisibles et les profils existants peuvent refaire le test depuis le profil.

Les identifiants SQL restent sur la VM dans `/etc/mintza/base_de_donnees.php`. Aucun export de base ni secret ne doit être ajouté à Git.

## Audios synthétiques de référence

30 fichiers MP3 basques ont été générés dans serveur/public/audio/references. La migration 05_audios_reference.sql les rattache aux exercices après déploiement des fichiers, sans les publier : sons à valider, textes à relire. Voir [la procédure et les crédits](REPETITION_ORALE.md#références-synthétiques-générées).

## Activation iOS de l’oral

Les 30 références sont publiées sur autorisation explicite de l’utilisateur par 06_publication_orale.sql, après les gardes mises à jour de la migration 04. L’API orale est séparée du contrat des 204 exercices écrits. Voir [le parcours iOS et le service permanent HiTZ](../serveur/VOCAL_IOS.md).

## Comptes v2

La migration 07_comptes_synchronises.sql ajoute les identifiants classiques, l’unicité des adresses et de l’identité Google, les versions de leçons et les tables de synchronisation. Elle est rejouable et ne supprime pas les utilisateurs. La réinitialisation autorisée est effectuée séparément après sauvegarde par serveur/deploiement/deployer_comptes.py. Voir ../COMPTES_SYNCHRONISATION.md.
