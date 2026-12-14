# Compte Mintza commun et progression synchronisée

Une ligne Utilisateur représente un compte Mintza. L’adresse normalisée est unique ; une identité Google peut être associée à ce même identifiant. La session Mintza est indépendante de la méthode de connexion. Google n’entraîne aucune fusion implicite par adresse : pour un compte classique déjà existant, se connecter classiquement puis ouvrir Profil → Méthodes de connexion → Associer Google. Le compte Google doit porter la même adresse vérifiée. Un compte Google peut ajouter un mot de passe dans ce même écran.

## Mot de passe et absence de SMTP

Les mots de passe sont hachés avec Argon2id (19 Mio, deux passes, un thread) sur la VM, jamais stockés dans le JSON du téléphone. Les jetons aléatoires de session sont dans le trousseau ; seules leurs empreintes sont stockées côté serveur. Les sessions durent 24 heures. Modifier un mot de passe nécessite l’ancien s’il existe, ou une nouvelle authentification Google explicite datant de moins de cinq minutes, et révoque les autres sessions. Les inscriptions ne permettent jamais de créer un administrateur.

Aucun SMTP n’est disponible. La possession d’une adresse saisie à l’inscription classique n’est donc pas vérifiée par e-mail ; elle ne permet aucune association automatique à Google. La récupération par e-mail reste explicitement indisponible. Si Google est déjà associé, son authentification permet de retrouver le compte ; le bouton « Réinitialiser ce mot de passe avec Google » déclenche une nouvelle authentification avant le remplacement. Il ne faut pas promettre une récupération du mot de passe classique sans service d’e-mail. Le profil n’expose aucun mot de passe ni hachage.

## Synchronisation

EtatUtilisateur stocke un état de progression et des révisions ; OperationUtilisateur mémorise les identifiants de tentatives et leur empreinte pour les réessais. Les accès sont identifiés par la session, jamais par un identifiant utilisateur libre fourni par le client.

Sur iOS, le résultat et l’opération d’envoi sont écrits atomiquement dans mintza-v2.json avant l’envoi. Chaque tentative a un UUID stable. Un réessai ne double ni activité ni XP. Les meilleurs scores sont conservés et les XP recalculés côté serveur. Les résultats écrits sont aussi reportés dans Progression ; leur total et la version de leçon sont vérifiés contre la base. Le serveur fixe les pourcentages oraux à partir des transcriptions, conserve le meilleur par phrase et ne permet pas de soumettre un score oral inventé depuis l’API de synchronisation.

Les données partagées sont prénom/nom/objectif, meilleurs résultats écrits et locaux, activité quotidienne, positionnement terminé et scores oraux. Les brouillons de positionnement restent locaux ; la carte, les demandes de commerces et les favoris locaux restent un chantier séparé.

Le serveur sérialise les écritures d’un utilisateur dans une transaction. Une ancienne modification du profil ou du positionnement ne remplace pas silencieusement une nouvelle : elle reste en attente avec un message. L’écran Profil permet une actualisation et un renvoi explicite des modifications en conflit. Les modifications créées pendant une requête sont rejouées sur l’accusé reçu ; une réponse tardive ne s’applique jamais après un changement de compte.

Les envois sont tentés après une sauvegarde, à l’ouverture/retour au premier plan et toutes les 15 secondes tant que l’app reste active et connectée. Une panne conserve la file, sans dialogue répétitif. Une session expirée impose une reconnexion puis reprend les envois. Il faut toujours joindre la VM via UPPA/VPN avec sa configuration actuelle. Tous les services utilisent désormais la configuration HTTPS ; les redirections des requêtes authentifiées sont refusées.

## Routes

| Route | Méthode | Usage |
| --- | --- | --- |
| auth-inscription | POST | Création classique et session |
| auth-connexion | POST | Session par mot de passe |
| auth-google | POST | Session Google existante ou nouveau compte |
| auth-associer-google | POST + Bearer | Association explicite au compte connecté |
| auth-mot-de-passe | POST + Bearer | Ajout ou changement du mot de passe |
| compte-etat | GET + Bearer | État courant |
| compte-synchroniser | POST + Bearer | Lots de tentatives et accusés |
| oral-transcrire | POST + Bearer et anti-CSRF | Transcription et persistance du meilleur score |

## Réinitialisation demandée

La réinitialisation des anciens comptes est une action de déploiement séparée, jamais un comportement normal d’une migration SQL. Le script serveur/deploiement/deployer_comptes.py effectue d’abord une sauvegarde SQL complète et une copie du code sous /root/sauvegardes, avec des droits privés. L’option --reinitialiser-comptes n’est acceptée qu’à la première installation v2. Les sessions, identités, utilisateurs, progressions et favoris antérieurs sont supprimés dans une transaction ; les leçons, exercices et commerces sont conservés, leurs anciens propriétaires sont détachés. Aucun compteur AUTO_INCREMENT d’utilisateur n’est remis à zéro.

L’application utilise un nouveau fichier mintza-v2.json. Au premier lancement de cette version sur chaque iPhone, elle supprime l’ancien mintza-v1.json, les anciens secrets locaux de Mintza et la précédente session. Une application ancienne déjà installée ne peut pas être effacée à distance : installer cette nouvelle version sur chaque appareil.

## Tests

- bash Tests/verifier-mvvm.sh : métier, quiz, positionnement, oral et vrai coordinateur de synchronisation injecté ; aucun accès au trousseau ou compte Google réel.
- php serveur/tests/comptes.php : 31 scénarios SQLite ; le même jeu est aussi exécuté sur une base MariaDB isolée pendant la livraison.
- php serveur/tests/authentification.php : signatures, audience, nonce, sessions et absence de fusion implicite.
- php serveur/tests/vocal.php : normalisation et calcul du pourcentage.
- serveur/tests/comptes_http.py : deux sessions simulant deux appareils, HTTPS réel et nettoyage des seuls comptes de test par l’opérateur.

Les tests ne remplacent pas la connexion Google réelle et l’essai sur deux iPhones. La réinitialisation retire les données antérieures : les nouveaux comptes commencent sans progression.
