# Architecture MVVM de Mintza

Le code iOS se trouve dans `Mintza/Mintza/`. Le backend PHP reste indépendant de cette refonte.

```text
Mintza/Mintza/
├── Application/    # Point d’entrée SwiftUI et retour OAuth
├── Modeles/        # Profil, commerce, demande, leçon, exercices et contrats de l’API
├── Metier/         # Règles des comptes, progression et validation des commerces
├── ViewModels/    # États observables et actions des écrans
├── Vues/          # Affichage, navigation et interactions SwiftUI
│   └── Composants/
├── Services/      # Réseau, fichier JSON, trousseau, localisation, traductions
│   └── Authentification/
├── Assets.xcassets
└── Localizable.xcstrings
```

## Circulation des données

Une vue affiche un modèle ou les propriétés de son ViewModel. Une action appelle une méthode du ViewModel. Celui-ci sollicite les règles métier ou un service, puis publie le nouvel état avec `@Published`. SwiftUI réactualise la vue.

```mermaid
flowchart LR
    Vue[Vue SwiftUI] --> VM[ViewModel]
    VM --> Metier[Règles métier]
    VM --> Service[Service ou dépôt]
    Metier --> Modele[Modèles métier]
    Service --> Stockage[JSON, trousseau ou API]
```

Les vues gardent leurs états strictement visuels : onglet sélectionné, caméra de la carte, focus clavier, dialogue et fenêtre ouverte. Les composants statiques n’ont pas besoin d’un ViewModel vide.

## Modèles et métier

Les entités `ProfilMintza`, `CommerceMintza`, `DemandeMintza`, `LeconMintza` et `ExerciceDistant` restent des `struct`. Les valeurs évitent les modifications partagées involontaires et conservent la compatibilité du JSON existant. MVVM n’impose pas de les transformer en classes.

Les classes métier regroupent les opérations :

- `ReglesCompte` : normalisation, validation et création d’un profil local ; rejet des doublons et du rôle administrateur à l’inscription.
- `GestionProgression` : modification du profil, meilleur résultat, activité et favoris.
- `GestionCommerces` : autorisations, validation géographique, soumission, modération et retrait.
- `CalendrierActivite` : clés de dates et semaine d’activité.

`BilanProgression` calcule les XP, les leçons terminées et les réussites. `ExerciceDistant` conserve la validation de son contenu et la correction de ses réponses.

## ViewModels

- `SessionViewModel` remplace `MagasinMintza`. Il représente la session et l’état partagé de l’application. Il coordonne les services et les classes métier, en publiant l’état seulement après une sauvegarde réussie.
- `CatalogueViewModel` remplace `CatalogueDistant`. Il charge le catalogue et gère le cache, l’erreur et le chargement.
- `ConnexionViewModel` et `InscriptionViewModel` gèrent les formulaires et leurs erreurs ; la connexion Google passe par un service.
- `AccueilViewModel` et `ApprentissageViewModel` sélectionnent les leçons à afficher.
- `LeconViewModel` charge les exercices.
- `QuizViewModel` et `ExercicesViewModel` gèrent une tentative, la correction, le score et la sauvegarde. Après correction, une réponse ne peut plus être changée. Une erreur de sauvegarde peut être réessayée sans perdre le résultat.
- `ProfilViewModel`, `ModifierProfilViewModel` et `ProgressionViewModel` gèrent le profil et la progression.
- `CarteViewModel` gère recherche, filtres et localisation ; `FicheCommerceViewModel` gère les favoris et l’itinéraire.
- `CommercantViewModel`, `FormulaireCommerceViewModel`, `AdministrationViewModel` et `ModerationViewModel` gèrent les écrans correspondants.

Les ViewModels d’écran reçoivent la session partagée lors des commandes. Les vues continuent d’observer `SessionViewModel` par `@EnvironmentObject`, ce qui évite de dupliquer l’état des comptes dans chaque écran.

## Services et dépendances

`DepotEtatMintza` définit le stockage de l’état. `DepotEtatJSON` conserve le cache `mintza-v2.json`, le format Codable et l’écriture atomique. Les anciens comptes v1 sont supprimés au premier lancement de cette version. Le dépôt et le coffre d’identifiants sont injectables dans `SessionViewModel`.

`CatalogueService` définit les lectures du catalogue. `ServiceCatalogue` utilise URLSession ; les tests injectent un catalogue en mémoire dans `CatalogueViewModel`.

`EnregistrementProgression` permet aux deux ViewModels de quiz d’enregistrer leurs résultats sans connaître le trousseau ni la session concrète.

Les services d’authentification sont séparés : `APIConnexion`, `ConfigurationConnexion`, `CoffreSessionMintza` et `ServiceConnexionGoogle`. Les secrets restent dans le trousseau. `LocalisationMintza` adapte Core Location ; il est détenu et observé par `CarteViewModel`.

## Vérifier les changements

Depuis la racine du dépôt, sur macOS avec Xcode installé :

```bash
bash Tests/verifier-mvvm.sh
xcodebuild -project Mintza/Mintza.xcodeproj -scheme Mintza \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/mintza-build CODE_SIGNING_ALLOWED=NO build
```

Le script compile les vrais modèles, règles métier, dépôt et ViewModels de parcours/catalogue/carte avec des dépendances en mémoire. Il ne contacte pas la VM, Google ou le trousseau. Il couvre validation des comptes, autorisations, meilleurs scores, favoris, persistance, déroulement des quiz et erreurs de sauvegarde/réseau.

La compilation et ces tests ne remplacent pas un essai manuel du retour Google, de la localisation et de la navigation sur un simulateur ou un iPhone.

## Ajouter une fonctionnalité

1. Définir les données dans `Modeles/` et les règles réutilisables dans `Metier/`.
2. Ajouter un service/protocole si la fonctionnalité lit ou écrit sur un système extérieur.
3. Placer l’état de présentation et les commandes dans un ViewModel `@MainActor`.
4. Relier la vue au ViewModel avec `@StateObject` et des bindings. Conserver `@State` pour la présentation visuelle.
5. Tester les règles et les parcours sensibles avec des dépendances en mémoire.

Les adresses HTTP/HTTPS, identifiants OAuth, traductions, schémas SQL et règles d’accès visiteur ne sont pas changés par cette refonte. Le besoin d’un certificat reconnu et d’un accès réseau à la VM reste le même.

## Démarrage et aperçu Xcode

La carte, le profil et la liste des leçons sont construits à leur premier accès ; un onglet déjà visité conserve sa navigation. Le changement de compte réinitialise ces écrans.

Le point d’entrée ne charge plus l’ancien stockage Core Data du modèle Xcode : les données utilisées par Mintza passent par le dépôt JSON et le trousseau. Les anciens fichiers Core Data sont conservés, sans être ouverts au lancement.

`ContentView(apercu: true)` (ou l’environnement Canvas de Xcode) injecte `DepotEtatApercu`, `CoffreIdentifiantsApercu` et `CatalogueApercu`. Le Canvas affiche un profil et des leçons fictifs, sans restaurer la session serveur, lire les comptes enregistrés ou appeler la VM. La connexion Google est désactivée dans ce mode et doit être testée dans le simulateur ou sur un iPhone.

Le script `Tests/verifier-mvvm.sh` vérifie aussi les données et les exercices des aperçus.

## Positionnement et contenus

TestPositionnement valide une banque indépendante de 72 questions embarquées. EvaluationPositionnement décide du palier, des confirmations et de l’arrêt (4 à 48 questions). PositionnementViewModel tire les variantes et conserve un brouillon reproductible (version, graine, réponses). Le résultat distingue palier étayé à l’écrit et premier palier à travailler. GestionProgression vérifie le compte cible lors des sauvegardes de brouillon et de résultat, sans attribuer de XP. SessionViewModel publie seulement après persistance réussie ; le résultat efface le brouillon. Les champs optionnels de ProfilMintza préservent les anciennes sauvegardes. La création locale et la première création du profil Google activent le parcours ; ContentView le présente après ouverture de session. Le profil propose de le refaire. L’accueil et l’apprentissage utilisent le niveau conseillé tout en laissant tous les niveaux accessibles.

database/outils/generer_contenus.py régénère la migration idempotente, le catalogue PHP et les données embarquées du Canvas à partir des sources JSON. Les leçons archivées restent en base pour préserver les références de progression.

Les seuils sont pédagogiques, non étalonnés. Les sources, la compatibilité des anciens résultats et les limites sont détaillées dans [POSITIONNEMENT.md](POSITIONNEMENT.md).

## Écouter puis répéter A1–B1

RepetitionOraleViewModel conduit une séance de deux phrases par leçon. Il dépend des protocoles RepetitionOraleService et AudioRepetitionService, implémentés par ServiceRepetitionOrale (HTTPS) et AudioRepetition (AVFoundation). VueRepetitionOrale gère l’affichage et les événements de scène. Ce parcours séparé préserve les anciens scores écrits et les sauvegardes. L’aperçu ne capture pas de son et n’appelle pas la VM. Voir [le contrat et le service](serveur/VOCAL_IOS.md).

## Comptes serveur v2

SessionViewModel coordonne CompteService et CoffreSessions, tous deux injectables. ServiceCompte utilise APIConnexion ; FusionSynchronisation applique les accusés sans perdre les opérations créées pendant l’envoi. Les identifiants utilisateur et sessions sont communs à Google et au mot de passe. Le cache devient mintza-v2.json ; l’ancien stockage est supprimé au premier lancement de cette version, conformément à la réinitialisation demandée. Voir COMPTES_SYNCHRONISATION.md.
