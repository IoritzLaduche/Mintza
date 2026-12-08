# Entraînement oral dans Mintza iOS

## Parcours utilisateur

Dans une leçon A1, A2 ou B1, le bouton « Écouter puis répéter » ouvre un entraînement de deux phrases. L’utilisateur écoute la référence, autorise le microphone, s’enregistre (15 secondes maximum), peut se réécouter puis envoie son audio. Le serveur renvoie les mots reconnus et indique si la phrase attendue a été retrouvée.

Une différence ne constitue pas automatiquement une faute de prononciation. L’utilisateur peut réessayer ou passer une phrase sans validation. Le bilan compte les phrases reconnues dans cette séance ; il ne modifie pas les scores écrits, les XP ou les anciennes sauvegardes. Aucun exercice oral n’est proposé en B2–C2.

La lecture utilise une session playback ; l’enregistrement active ensuite une session playAndRecord. Le fichier WAV évite de dépendre d’un encodeur AAC à basse fréquence. La VM convertit ce fichier en 16 kHz pour HiTZ. En cas d’échec, un message distingue session, absence d’entrée et préparation ; un code système sans contenu audio permet le diagnostic.

Le microphone, le minuteur et la lecture s’arrêtent lors d’une interruption, du passage en arrière-plan ou de la fermeture. Une permission qui arrive après fermeture ne démarre pas une capture. Les réponses réseau tardives sont ignorées. L’aperçu Xcode ne lance ni microphone ni requête vocale.

## Architecture MVVM

- Modeles/RepetitionOrale.swift : contrat des phrases et du résultat, contrôle des URL de référence HTTPS sur le même serveur.
- Metier/ServicesRepetitionOrale.swift : interfaces injectables réseau/audio.
- Services/AudioRepetition.swift : AVAudioApplication, AVAudioSession, AVAudioRecorder WAV PCM mono 16 bits à la fréquence matérielle (au plus 48 kHz), AVAudioPlayer et nettoyage du fichier temporaire.
- Services/ServiceRepetitionOrale.swift : URLSession éphémère, sessions techniques, envoi multipart et refus des redirections.
- ViewModels/RepetitionOraleViewModel.swift : états, erreurs réessayables, annulation et bilan de séance.
- Vues/VueRepetitionOrale.swift : interface et localisation français/basque.

L’envoi utilise la même adresse HTTPS MintzaAuthURL que la connexion Google. Aucun secret serveur n’est embarqué. Aucun contournement de la vérification TLS n’est ajouté : l’appareil doit reconnaître le certificat de test actuel de la VM, ou un certificat public valide doit être déployé. L’accès réseau UPPA/VPN reste nécessaire.

## Routes PHP

| Méthode | Route | Rôle |
| --- | --- | --- |
| GET | oral-exercices&idLecon=... | Phrases publiées A1–B1 de la leçon. |
| GET | oral-session | Cookie éphémère et jeton anti-CSRF. |
| POST multipart | oral-transcrire | Champs exercice et audio, en-tête X-Mintza-CSRF. |

Le catalogue écrit conserve son ancien contrat et ses 204 exercices. Les 30 exercices oraux sont exposés séparément pour ne pas casser les anciennes versions iOS qui ne décodent que sept formats.

Le catalogue reste public comme les routes écrites existantes. La session technique anti-CSRF n’est pas une authentification de compte Google. Cela permet aux comptes locaux du prototype de pratiquer également ; l’interface iOS conserve son accès réservé aux utilisateurs connectés. Cette version ne crée aucune progression serveur et ne constitue pas un contrôle d’accès individuel pour une future exposition publique sur Internet.

Le serveur vérifie la session, l’exercice publié et le fichier, puis applique une limite de 20 envois par minute et par adresse. La comparaison est faite côté PHP avec la correction enregistrée, en normalisant casse, ponctuation et espaces. Les lettres restent distinctes. La réponse contient transcription, reconnue et dureeTraitement, avec une estimation de correspondance des mots.

Les données audio sont envoyées uniquement sur action explicite. PHP les transmet en interne à 127.0.0.1:8765 avec un secret hors du dépôt. Les fichiers sont supprimés à la fin du traitement, sans stockage de la transcription dans les journaux. Les compteurs de limitation ne contiennent qu’une empreinte d’adresse et des dates.

## Service HiTZ sur la VM

Le service systemd mintza-vocal utilise un compte dédié sans accès au dossier root. Son environnement Python est une copie de l’environnement d’essai testé ; les essais existants ne sont pas modifiés. Le modèle public est copié sous /opt/mintza/vocal-service/modeles.

Le service charge le modèle une fois, traite un seul enregistrement à la fois et renvoie HTTP 429 si un autre traitement est en cours. L’iPhone conserve alors son enregistrement pour permettre un nouvel essai. Les formats et la durée sont contrôlés par FFprobe/FFmpeg ; la conversion interne produit du WAV mono 16 kHz. Les décodeurs réseau sont désactivés.

Les fichiers temporaires sont sur disque sous /var/lib/mintza-vocal/tmp : /tmp est un tmpfs sur la VM, dont l’usage pendant le chargement du modèle mettait la mémoire sous pression. Les répertoires d’enregistrement résiduels sont nettoyés au démarrage après un éventuel arrêt brutal.

Le compte système, les protections systemd et les limites MemoryHigh=1500M / MemoryMax=1700M sont décrits dans deploiement/mintza-vocal.service. Le port reste strictement local. Le premier chargement prend environ une minute ; ensuite seule la transcription est effectuée à chaque envoi. Un service arrêté ou en cours de chargement donne une erreur réessayable.

Les fichiers privés /etc/mintza/vocal.env et /etc/mintza/vocal.php sont générés sur la VM et ne doivent pas être ajoutés au dépôt. L’installateur deploiement/installer_vocal.py nécessite root et l’installation HiTZ d’essai existante.

Commandes d’exploitation :

    systemctl status mintza-vocal
    journalctl -u mintza-vocal -n 30 --no-pager
    systemctl restart mintza-vocal

## Publication des références

La migration 06_publication_orale.sql publie uniquement les 30 clés et empreintes connues, après les migrations 04 et 05. Le statut audio devient valide et le statut du texte autorisee_utilisateur, sauf si une relecture était déjà enregistrée. L’origine demande_utilisateur et l’absence de relecture enseignante sont explicites dans validationPublication. Il s’agit d’une autorisation d’utilisation du prototype, pas d’une certification linguistique.

L’ancien manifeste garde les informations de génération. publication.json décrit la décision ultérieure ; il ne falsifie pas le rapport ASR original.

## Validation

- Suite Swift métier et MVVM : permission refusée, capture après écoute, réécoute, erreurs réessayables, interruption, réponse tardive ignorée et arrêt automatique.
- Compilation de la cible iOS et des descriptions microphone FR/EU.
- Tests Python du service avec audios synthétiques : format, durée, suppression, secret interne et concurrence.
- Tests MariaDB dans une base jetable : publication, audit et réimport.
- Tests HTTP réels avec un M4A synthétique : phrase reconnue, phrase différente refusée, audio invalide, session, concurrence et maintien des 204 exercices écrits.

La capture depuis le microphone réel d’un iPhone doit encore être essayée par l’utilisateur. Les tests n’enregistrent pas le microphone de son ordinateur.

## Pourcentage fondé sur la transcription

Le résultat inclut maintenant evaluation : pourcentage entier 0–100, substitutions, omissions, ajouts et motsAttendus. Le calcul utilise une distance de Levenshtein entre mots, après la même normalisation Unicode/casse/ponctuation que précédemment. Chaque remplacement, omission et ajout coûte une unité. La meilleure variante autorisée est retenue.

Formule : arrondi de 100 × max(0, 1 − (remplacements + omissions + ajouts) / mots attendus). Une différence restante plafonne le résultat à 99 pour ne pas afficher 100 par simple arrondi. Une transcription vide vaut 0. Par exemple, « kafe mesedez » face à « kafe bat mesedez » donne 67 %, avec un mot oublié.

L’interface affiche « Prononciation estimée », « Comparaison des mots reconnus » et le détail des trois différences, en français et basque. Cela ne mesure pas les phonèmes ; une erreur ASR peut influencer le pourcentage. Le statut reconnue conserve son sens strict de correspondance exacte, sans nouveau seuil arbitraire de réussite. Le bilan conserve son nombre de phrases reconnues et les scores écrits restent inchangés.

Le contrat reste compatible : les anciens clients ignorent evaluation ; le nouveau client accepte son absence sans inventer de score. Aucune migration SQL et aucun nouveau modèle ne sont nécessaires.
