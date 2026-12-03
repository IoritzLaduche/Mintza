# Écouter puis répéter — données A1, A2 et B1

État au 2 décembre 2026 : les 30 références ont été autorisées à la demande de l’utilisateur et publiées pour le parcours oral iOS. Le statut autorisee_utilisateur distingue cette décision d’une relecture par un enseignant. Les migrations 04 et 05 ci-dessous décrivent la préparation initiale ; la migration 06 applique la publication. Voir [le fonctionnement iOS et du service](../serveur/VOCAL_IOS.md).

## Périmètre de cette livraison

La migration 04_repetition_orale.sql ajoute le type ecouter_repeter à Exercice et prépare 30 exercices : deux pour chacune des 15 leçons actives A1–B1, soit dix par niveau. Aucun exercice oral n’est ajouté aux niveaux B2, C1 ou C2. C’est le périmètre choisi pour Mintza, sans prétendre qu’un niveau B2 garantit à lui seul une prononciation parfaite.

La migration 04 prépare la base. Une génération séparée a ensuite créé 30 références synthétiques ; la migration 05 renseigne leurs métadonnées avec le statut a_valider. L’API de transcription et l’interface iOS ne sont pas encore implémentées. Le service expérimental HiTZ et les fichiers d’essai existants ne sont pas modifiés.

## Contrat de données

Exercice conserve ses colonnes actuelles. Deux champs sont ajoutés :

| Champ | Rôle |
| --- | --- |
| cleContenu | Clé unique et stable, nullable pour les anciens exercices. Évite les doublons lors des réimports. |
| publie | Vrai par défaut pour conserver les exercices écrits existants ; faux pour les 30 brouillons oraux. |

Pour ecouter_repeter, contenuExo contient :

- version : version du contrat JSON, actuellement 1 ;
- consigne.fr / consigne.eu : instructions français/basque ;
- phrase : phrase de référence en basque ;
- traduction.fr : aide de compréhension ;
- langueAudio : eu ;
- dureeMaxSecondes : maximum d’enregistrement utilisateur, actuellement 15 ;
- audioReference.cle : clé stable de la future ressource audio ;
- audioReference.url : null tant que le son n’existe pas ;
- audioReference.statut : a_produire, a_valider ou valide ;
- audioReference.source / licence : origine et droits du futur enregistrement ;
- validationPedagogique : a_relire, relue ou autorisee_utilisateur ;
- explication.fr / explication.eu : retour rappelant que reconnaissance et note de prononciation sont différentes.

reponseExo contient le mode repetition_guidee et textesAcceptes, un tableau de transcriptions admissibles incluant la phrase de référence. Les variantes doivent représenter le même énoncé, pas des paraphrases acceptables dans un exercice de conversation libre. Aucune note de prononciation, aucun seuil arbitraire de similarité et aucun score de confiance HiTZ ne sont enregistrés comme vérité pédagogique.

Les phrases sont courtes en A1 (salutations, café, achats, lieux), plus liées en A2 (habitudes, rendez-vous, passé, trajet), et contextualisées en B1 (expérience, opinion, condition, discours rapporté). Toutes restent à relire par un enseignant de basque avant enregistrement.

## Publication et protection du client actuel

Les 30 exercices sont initialement non publiés, avec URL audio nulle et statut a_produire. Une valeur d’URL fictive n’est pas utilisée pour simuler un audio disponible.

Les triggers vérifient l’insertion et la modification des exercices oraux : niveau A1/A2/B1, champs obligatoires, durée, clé audio, tableaux de réponses et présence de la phrase attendue. Ils empêchent aussi de déplacer vers B2–C2 une leçon contenant ce format.

La publication exige un texte marqué relu et un audio marqué valide, accompagné d’une URL, d’une source et d’une licence. Ces gardes contrôlent les métadonnées : elles ne prouvent pas que le fichier distant existe, correspond au texte ou dispose réellement des droits déclarés. Cela reste à vérifier dans le futur workflow audio.

Le lecteur PHP du catalogue est protégé avant l’import : il continue de ne transmettre que les sept formats écrits compris par le client iOS actuel. Il masque les exercices non publiés et les formats inconnus. Le nouveau type restera exclu de ce contrat même si son indicateur publie passe à vrai, jusqu’à une livraison coordonnée du contrat oral et de l’application.

La version PHP fournie fonctionne également avant la migration, quand publie n’existe pas encore. Le catalogue de démonstration et le Canvas restent inchangés : 30 leçons et 204 exercices écrits.

## Migration et réimport

Ordre pour une installation existante :

1. Sauvegarder la base dans un répertoire privé.
2. Déployer serveur/sources/acces_donnees/catalogue.php pour protéger les clients actuels.
3. Vérifier que les migrations précédentes ont fourni les 30 leçons.
4. Importer database/04_repetition_orale.sql, sans option --force.
5. Contrôler les totaux ci-dessous.

Le SQL cible mintza_maquette et nécessite les droits ALTER, CREATE ROUTINE et TRIGGER en plus des lectures/écritures. Il a été testé avec MariaDB 11.8.6. Il utilise notamment des syntaxes MariaDB ; ce n’est pas une migration annoncée compatible avec toutes les versions de MySQL.

Les DDL MariaDB sont auto-validés séparément. L’import des 30 lignes est transactionnel : une leçon absente/ambiguë ou un ordre occupé par un exercice tiers fait échouer tout l’import des données. Cela n’annule pas les ajouts de structure déjà effectués.

Les 24 leçons récentes sont résolues par leur clé de contenu ; les trois leçons thématiques historiques ciblées sont résolues par titre et niveau, sans dépendre de leurs identifiants numériques. Un titre historique dupliqué provoque une erreur plutôt qu’un rattachement arbitraire.

Les nouveaux exercices utilisent les ordres 1001 et 1002, après les exercices écrits. Si ces places sont déjà occupées par un autre contenu, la migration refuse de l’écraser.

Un réimport conserve les identifiants, les textes corrigés, les fichiers audio renseignés et les états de validation/publication existants. La banque sert à insérer les lignes manquantes ; une correction future d’une ligne existante nécessite une migration éditoriale explicite. Rejouer la migration 03 des exercices écrits ne supprime pas les exercices oraux.

Aucun utilisateur, mot de passe, jeton, favori ou résultat n’est supprimé. Les exercices oraux ne sont pas ajoutés au dénominateur des scores du client actuel puisqu’ils ne lui sont pas transmis.

## Contrôles SQL

Après l’import initial, cette requête doit donner A1=10, A2=10 et B1=10 :

    SELECT l.niveauLecon, COUNT(*) AS exercices, SUM(e.publie) AS publies
    FROM Exercice e JOIN Lecon l USING(idLecon)
    WHERE e.typeExo = 'ecouter_repeter'
    GROUP BY l.niveauLecon;

Le nombre de publiés doit être zéro. Sur la base du projet, le catalogue actif reste à 204 exercices écrits, auxquels s’ajoutent 30 brouillons oraux. Les exercices archivés historiques peuvent augmenter le nombre total de lignes stockées.

## Régénération et tests

Depuis la racine du dépôt :

    python3 database/outils/generer_repetition_orale.py
    python3 database/outils/generer_repetition_orale.py --verifier
    php serveur/tests/verifier.php
    python3 database/tests/verifier_repetition_orale.py

Le test MariaDB crée une base mintza_test_oral_<suffixe>, y importe des fixtures et la supprime dans son bloc de nettoyage. Il requiert un client mariadb et les droits de créer/supprimer cette base. Il ne consulte ni ne modifie les données de mintza_maquette.

Les contrôles couvrent ancien schéma, base et tables en collation uca1400 ou unicode_ci, ainsi que leur mélange, contenu, niveaux interdits, publication prématurée, réponses invalides, réimport, maintien d’un audio validé, collisions, leçon manquante et préservation de l’utilisateur/progression témoin.

## Références synthétiques générées

Les fichiers sont dans serveur/public/audio/references : 30 MP3 mono, un manifeste avec textes, durées et empreintes SHA-256, la fiche de la voix, les crédits, une page d’écoute et un rapport de contrôle ASR.

La voix est eu_ES-antton-medium de Piper, basée sur le jeu Itzune/antton-dataset et les ressources HiTZ/Aholab. La fiche de la ressource indique CC BY 4.0 ; ATTRIBUTION.md conserve les crédits. La révision du modèle, ses empreintes, la version de Piper et les paramètres sont dans manifest.json. Le moteur et les poids restent dans un environnement séparé de la VM, hors du dépôt.

La génération ponctuelle a utilisé Piper 1.8.0, un débit légèrement ralenti (length_scale 1.1) et un volume de 0.9. Les fichiers sont encodés en MP3 mono à 128 kbit/s ; les originaux WAV restent dans /opt/mintza/vocal-tts-reference/generation-20261202/wavs sur la VM.

Les contrôles ont vérifié le décodage complet, les empreintes, la présence de 30 fichiers distincts et les durées (toutes inférieures à 15 secondes). Un contrôle automatique HiTZ a retrouvé les 30 phrases après normalisation de la casse et de la ponctuation. Cela ne remplace ni une écoute humaine ni une validation de prononciation : les audios restent a_valider et les textes a_relire.

La migration 05_audios_reference.sql doit être importée après la migration 04 et le déploiement des fichiers. Elle renseigne URL relative, source, licence, voix, durée et empreinte sans publier les exercices. Elle préserve les audios déjà validés et refuse les phrases modifiées ou les ressources différentes déjà en attente.

Les URL sont relatives au point d’entrée API : audio/references/...mp3 se résout par exemple sous /api/audio/references/...mp3 sur la VM actuelle.

Régénération technique :

    python3 database/outils/generer_audios_reference.py --modele CHEMIN.onnx --sortie NOUVEAU_DOSSIER_MP3 --wavs NOUVEAU_DOSSIER_WAV
    python3 database/outils/preparer_references_audio.py
    python3 database/outils/preparer_references_audio.py --verifier
    python3 database/tests/verifier_audios_reference.py

Le premier script nécessite Piper, sa voix/configuration, MODEL_CARD, SOURCE.json et FFmpeg dans un environnement isolé. Il refuse d’écraser des audios existants. Le second script utilise uniquement la bibliothèque standard Python et vérifie les ressources avant de générer la migration et la page d’écoute. La source JSON de la migration 04 reste la banque initiale de brouillons ; le manifeste décrit les ressources réellement générées.

## Étapes suivantes

Faire relire les 30 phrases et écouter les 30 sons synthétiques pour vérifier la naturalité, l’accentuation et la prononciation. Corriger ou remplacer les ressources si nécessaire, puis seulement valider leurs métadonnées. Les binaires ne sont pas stockés dans le JSON.

Implémenter ensuite la route orale authentifiée, un service Python persistant gardant HiTZ en mémoire, puis la vue MVVM « écouter, enregistrer, réécouter, voir ce qui a été compris ». La comparaison devra notamment normaliser la casse, la ponctuation et les espaces sans effacer des différences linguistiques pertinentes. Une transcription différente doit pouvoir conduire à un nouvel essai, sans être automatiquement qualifiée de mauvaise prononciation.
