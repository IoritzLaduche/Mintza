# Positionnement adaptatif de Mintza

Version : 2026-11-20-adaptatif-v2. Le résultat sert à choisir des leçons. Il ne constitue ni une certification CECRL ni une équivalence à un examen HABE.

## Sources et compétences de référence

Sources officielles consultées le 20 novembre 2026 :

- [Conseil de l’Europe, CEFR Companion Volume, 2020](https://rm.coe.int/cefr-companion-volume-with-new-descriptors-2020/16809ea0d4) : pagination imprimée, p. 54 (lecture générale), pp. 55–60 (orientation, information, argumentation et inférences), p. 132 (correction grammaticale), pp. 140–141 (cohésion et précision).
- [HABE, présentation officielle du HEOC](https://www.habe.euskadi.eus/helduen-euskalduntzearen-oinarrizko-curriculuma-heoc/webhabe00-edukiak/eu/) : adaptation des six niveaux au basque et à son contexte sociolinguistique, approche communicative et actions en situation.
- [HABE, HEOC, deuxième édition, 2021](https://www.habe.euskadi.eus/contenidos/informacion/curriculuma/eu_9716/adjuntos/HEOC-2021-DIGITALA.pdf) : synthèse pp. 35–37 ; chapitres des niveaux indiqués ci-dessous. Utiliser la pagination imprimée, distincte du compteur PDF.

Synthèse des attentes en lecture, paraphrasée à partir du CECRL ; les tâches de la dernière colonne sont des choix éditoriaux de Mintza, à valider, et non des questions officielles :

| Niveau | Attentes de référence en lecture | Chapitre HEOC 2021 | Application choisie dans Mintza |
| --- | --- | --- | --- |
| A1 | Comprendre de très courts messages, des mots familiers et des phrases simples. | pp. 85–106 | Horaires, rendez-vous, présentation, demande et remerciement. |
| A2 | Comprendre des textes courts sur des besoins concrets et familiers. | pp. 107–134 | Changement de rendez-vous, consignes successives, récit au passé, invitation. |
| B1 | Comprendre des textes factuels directs dans des domaines familiers. | pp. 135–168 | Raisons d’une décision, récit, message rapporté, opinion assortie d’une réserve. |
| B2 | Lire de manière autonome, suivre des positions et une argumentation. | pp. 169–206 | Projet collectif, hypothèse, concession, reformulation et réclamation. |
| C1 | Comprendre en détail des textes complexes, y compris des points de vue implicites. | pp. 207–248 | Portée d’un rapport, modalités, reprises, demande indirecte et registre formel. |
| C2 | Comprendre des écrits abstraits et complexes, les nuances stylistiques et les implicites. | pp. 249–276 | Polyphonie, citation décontextualisée, ironie, restrictions et portée de la négation. |

Le HEOC associe réception et production, à l’oral et à l’écrit. Il considère aussi l’adéquation, la cohérence, la cohésion, la fluidité, la richesse et la correction. Reconnaître une forme dans un QCM ne démontre donc pas qu’on sait la produire. Mintza n’échantillonne ici qu’une partie de la réception écrite.

## Audit du test précédent

Le test fixe présentait 24 questions, soit quatre par niveau, à tous les utilisateurs. Le premier score inférieur à 3/4 déterminait le niveau conseillé.

- Représentativité faible : un petit nombre de questions couvrait imparfaitement les activités de lecture ; trop peu de supports développés et de compétences identifiées.
- Plusieurs items avancés pouvaient être abordés par une interprétation en français ou une logique générale plutôt que par une lecture réelle du basque.
- Une série unique favorisait la mémorisation ; des distracteurs très éloignés de la réponse réduisaient leur pouvoir discriminant.
- Tous les débutants voyaient les paliers C1–C2, sans intérêt pour leur orientation.
- Deux erreurs A1 bloquaient mécaniquement la recommandation, même si les autres réponses étaient avancées.
- Le seuil de 3/4 n’avait pas de confirmation ni de couverture minimale des compétences.
- Le bilan ne séparait pas palier étayé et niveau de travail ; les réponses partielles étaient perdues à l’interruption.

## Banque originale et indépendante

Le fichier Mintza/Mintza/Ressources/positionnement.json contient 72 questions originales, indépendantes des exercices d’apprentissage et des données SQL. Chaque niveau possède douze questions : trois variantes dans chacune des quatre catégories suivantes.

1. Comprendre les informations.
2. Comprendre les formes en contexte.
3. Suivre les liens du texte.
4. Interpréter l’intention et le registre.

Ces catégories organisent l’échantillonnage du prototype ; ce ne sont pas quatre échelles officielles ni quatre scores certifiés.

Pour chaque catégorie, deux variantes servent au premier passage et une troisième à la confirmation. Les deux variantes initiales partagent un support, mais une seule est présentée dans une tentative. La confirmation utilise un autre support. Les choix et les questions sont tirés dans un ordre renouvelé. La banque reste trop petite pour empêcher la mémorisation après de nombreuses tentatives.

Chaque objet comporte un identifiant stable, le niveau visé, la catégorie, l’étape de tirage, un objectif, un support en basque, une consigne en basque et en français, quatre réponses en basque, une clé unique, une explication en français et en basque, une référence et un statut de relecture. Le champ difficulte vaut 1 pour le passage initial et 2 pour la confirmation : il ne représente pas une mesure psychométrique.

Les textes deviennent en moyenne plus longs, les relations plus complexes et les distinctions plus fines. Les contenus avancés demandent la lecture du basque ; les textes d’ironie et de citation ne fournissent pas leur propre commentaire explicatif. Les informations nécessaires restent dans le support, sans expertise scientifique ou connaissance culturelle obligatoire.

Une première relecture éditoriale a corrigé des accords, précisé des consignes et supprimé des distracteurs sémantiquement équivalents à la clé. Les contrôles automatiques garantissent la structure et la présence d’une clé, pas son incontestabilité linguistique. Le statut de toutes les questions reste a_relire.

## Progression et calcul

Le moteur EvaluationPositionnement commence en A1. Il présente quatre questions, une par catégorie, avant de décider.

| Réussite au premier groupe | Suite |
| --- | --- |
| 0 ou 1 sur 4, tout niveau | Arrêt au palier à travailler. |
| 2 ou 3 sur 4 | Quatre confirmations, une par catégorie. |
| 4 sur 4 en A1, A2 ou B1 | Palier étayé, passage au suivant. |
| 4 sur 4 en B2, C1 ou C2 | Quatre confirmations obligatoires. |

Après confirmation, il faut au moins 6/8 ET une réponse correcte dans chaque catégorie pour étayer le palier. Ainsi, un 6/8 avec 0/2 dans une catégorie ne suffit pas. Une erreur initiale isolée peut être rattrapée par 4/4 aux confirmations. Aucune moyenne globale ne permet de contourner un palier insuffisamment documenté.

Le test s’arrête au premier palier non étayé ou après C2. Il dure entre 4 et 48 questions ; un parcours entièrement correct en utilise 36. Il ne mesure pas le temps et n’affiche pas une durée estimée non vérifiée.

Deux informations sont conservées :

- niveauMaitrise : dernier palier étayé dans les compétences effectivement testées, affiché comme « Palier étayé à l’écrit ». Aucun si le test n’a pas étayé A1.
- niveauRecommande : premier palier à travailler, ou C2 si tous les paliers sont étayés. Ce champ continue d’orienter les leçons.

Exemple : A1 et A2 étayés, B1 insuffisant → palier étayé A2, démarrage conseillé B1. Si A1 n’est pas étayé → démarrage A1, sans prétendre qu’A1 est déjà maîtrisé. Le raccourci débutant produit aussi A1 sans maîtrise attribuée.

« Je ne sais pas » n’apporte aucune preuve de maîtrise et vaut zéro, comme une réponse fausse ; aucune pénalité supplémentaire n’est appliquée. Une différence d’au moins trois bonnes réponses entre les deux groupes déclenche une mention d’orientation à confirmer. Ce signal n’identifie ni fraude ni trouble de l’apprentissage.

Les quatre options, le tirage renouvelé, la couverture et les confirmations limitent les réussites fortuites. Ils ne les rendent pas impossibles. Les seuils, la règle d’arrêt et le signal d’hétérogénéité sont des choix pédagogiques non étalonnés, à ajuster sur des réponses réelles avec un enseignant. Aucune probabilité de « niveau vrai » n’est annoncée.

## Architecture, sauvegarde et parcours

- Modeles/Positionnement.swift décrit la banque, les réponses, le résultat et le brouillon.
- Metier/EvaluationPositionnement.swift porte les règles, sans SwiftUI.
- ViewModels/PositionnementViewModel.swift gère le tirage, les réponses et la reprise.
- Metier/GestionProgression.swift vérifie le compte cible et modifie une copie de son profil.
- SessionViewModel persiste la copie avant de publier le nouvel état ; un échec reste réessayable.
- VuePositionnement présente les questions et le bilan, puis les corrections à la fin seulement.

Le brouillon conserve la version, la graine et les réponses. Après chaque réponse et à la mise en arrière-plan, il est enregistré dans le profil local. La reprise rejoue le tirage et vérifie les identifiants ; elle restitue la prochaine question et l’ordre de ses choix. Une version incompatible ou un brouillon invalide propose une nouvelle tentative. Le choix sélectionné mais non validé n’est pas conservé. En cas d’échec d’écriture, seules les réponses encore en mémoire sont disponibles jusqu’à une nouvelle sauvegarde réussie.

Le résultat final efface le brouillon sans accorder de XP, valider une leçon ou effacer les progrès. Les résultats de l’ancien test restent lisibles et ne sont pas recalculés. Les champs ajoutés sont optionnels ; le fichier mintza-v1.json conserve son nom.

Le déclenchement reste en place pour les nouveaux comptes locaux et pour la première création du profil local Google. Les profils existants ne sont pas forcés de repasser un test. Le profil propose de refaire le test ; une tentative interrompue est reprise sur le même appareil. L’accueil et Apprendre utilisent toujours le niveau conseillé, avec accès manuel à tous les niveaux. L’interface et les explications sont disponibles en français et en basque.

Aucune migration de base n’est nécessaire. Ni le brouillon ni le résultat ne sont synchronisés avec le serveur ou entre téléphones.

## Vérification

La suite Tests/verifier-mvvm.sh couvre notamment :

- banque complète, identifiants uniques, catégories, variantes et clés ;
- débutant, intermédiaire, avancé, erreur A1 isolée, déficit d’une catégorie, confirmations B2 et maximum de 48 questions ;
- arrêt au bon palier pour chacun des six niveaux, absence de répétition et renouvellement des supports ;
- 1 000 parcours aléatoires et 100 parcours choisissant la réponse la plus longue ;
- réponses incohérentes, identifiants invalides, doublons et saut de palier ;
- interruption, reprise déterministe, brouillon corrompu ou d’une ancienne version ;
- sauvegarde réelle sur disque, erreur d’écriture, réessai, compte cible et compatibilité des anciens profils/résultats ;
- orientation de l’accueil et de l’apprentissage, conservation du choix manuel et absence de XP.

Les simulations sont des garde-fous de régression. Elles n’établissent pas la sensibilité, la spécificité ou la validité du test. La connexion Google réelle et les manipulations visuelles complètes ne sont pas simulées par cette suite métier ; leur point d’entrée est conservé et l’intégration est compilée avec la cible iOS.

## Relecture et validation encore nécessaires

Toutes les questions, consignes et traductions doivent être relues par un enseignant de basque, en priorité les nuances C1–C2. Vérifier l’euskara batua, l’adéquation au niveau HEOC, les distracteurs, l’unicité sémantique de la clé, les registres et la naturalité des formulations. Le champ validationPedagogique ne doit devenir relue qu’après cette vérification ; incrémenter la version de banque si les items changent.

Les niveaux affectés aux items restent des hypothèses éditoriales. Certains peuvent s’avérer plus faciles ou difficiles qu’annoncé. Les supports C1–C2 restent des extraits courts face à l’étendue des exigences officielles : ils n’évaluent pas l’endurance de lecture sur des textes longs, tous les genres ou toutes les variétés du basque.

Avant de présenter l’orientation comme fiable, conduire un pilote avec des apprenants de niveaux connus, comparer aux évaluations d’enseignants, analyser les erreurs et le fonctionnement des distracteurs, élargir la banque et ajuster les seuils. Ajouter des tâches évaluées d’écoute, de parole et d’écriture si l’objectif devient une estimation globale.
