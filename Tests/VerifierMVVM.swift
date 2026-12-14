import Foundation

@MainActor
private final class ResultatsMemoire: EnregistrementProgression {
    var tentatives: [(Int, Int)] = []
    var echouer = false
    func terminer(_ lecon: LeconMintza, score: Int) throws { try noter(score, total: lecon.questions.count) }
    func terminer(_ lecon: LeconDistante, score: Int, total: Int) throws { try noter(score, total: total) }
    private func noter(_ score: Int, total: Int) throws {
        if echouer { throw ErreurMintza("Stockage indisponible") }
        tentatives.append((score, total))
    }
}

private final class CatalogueMemoire: CatalogueService {
    var appels = 0
    var echouer = false
    let contenu: [LeconDistante]
    init(_ contenu: [LeconDistante]) { self.contenu = contenu }
    func lecons() async throws -> [LeconDistante] {
        appels += 1
        if echouer { throw ErreurMintza("Hors ligne") }
        return contenu
    }
    func exercices(idLecon: Int) async throws -> [ExerciceDistant] { [] }
}

@MainActor
private final class PositionnementMemoire: ConservationPositionnement {
    var resultat: ResultatPositionnement?
    var brouillon: BrouillonPositionnement?
    func sauvegarderPositionnement(_ brouillon: BrouillonPositionnement, pour profilID: UUID) throws {
        if echouer { throw ErreurMintza("Stockage indisponible") }
        self.brouillon = brouillon
    }
    func effacerBrouillonPositionnement(pour profilID: UUID) throws {
        if echouer { throw ErreurMintza("Stockage indisponible") }
        brouillon = nil
    }

    var echouer = false
    func enregistrerPositionnement(_ resultat: ResultatPositionnement, pour profilID: UUID) throws {
        if echouer { throw ErreurMintza("Stockage indisponible") }
        self.resultat = resultat
    }
}

@main
struct VerifierMVVM {
    @MainActor
    static func main() async throws {
        let racine = URL(fileURLWithPath: CommandLine.arguments[1])
        var verifications = try await verifierParcoursOral()
        verifications += try await verifierSynchronisation()
        func verifier(_ condition: @autoclosure () -> Bool, _ contexte: String) {
            precondition(condition(), contexte)
            verifications += 1
        }
        func doitRefuser(_ contexte: String, _ action: () throws -> Void) {
            do { try action(); preconditionFailure(contexte) } catch { verifications += 1 }
        }
        let apprenant = try ReglesCompte.creer(prenom: "  Ane ", nom: " Test ", email: " ANE@EXEMPLE.FR ", motDePasse: "abcdefgh", role: .apprenant, profils: [])
        verifier(apprenant.email == "ane@exemple.fr" && apprenant.prenom == "Ane", "Normalisation inscription")
        doitRefuser("Pas d'auto-inscription administrateur") {
            _ = try ReglesCompte.creer(prenom: "A", nom: "B", email: "a@b.fr", motDePasse: "abcdefgh", role: .administrateur, profils: [])
        }
        doitRefuser("Adresse déjà utilisée") {
            _ = try ReglesCompte.creer(prenom: "A", nom: "B", email: "ANE@EXEMPLE.FR", motDePasse: "abcdefgh", role: .apprenant, profils: [apprenant])
        }
        doitRefuser("Mot de passe trop court") {
            _ = try ReglesCompte.creer(prenom: "A", nom: "B", email: "a@b.fr", motDePasse: "court", role: .apprenant, profils: [])
        }
        var etat = EtatMintza()
        etat.profils = [apprenant]; etat.session = apprenant.id
        let lecon = LeconMintza.toutes[0]
        try GestionProgression.terminer(lecon, score: 4, etat: &etat)
        try GestionProgression.terminer(lecon, score: 2, etat: &etat)
        verifier(etat.profils[0].scores[lecon.id] == 4, "Conservation meilleur score local")
        verifier(etat.profils[0].activites[CalendrierActivite.cleJour()] == 2, "Une activité par tentative")
        doitRefuser("Score hors limites") { try GestionProgression.terminer(lecon, score: 6, etat: &etat) }
        let distante = LeconDistante(idLecon: 1, titreLecon: "Kaixo", niveauLecon: "A1", descriptionLecon: nil, ordreLecon: 1)
        try GestionProgression.terminer(distante, score: 2, total: 3, etat: &etat)
        try GestionProgression.terminer(distante, score: 1, total: 3, etat: &etat)
        verifier(etat.profils[0].resultatsDistants?["1"]?.bonnesReponses == 2, "Meilleur score distant")
        doitRefuser("Objectif hors limites") { try GestionProgression.modifierProfil(prenom: "Ane", nom: "Test", objectif: 6, etat: &etat) }
        let commerce = CommerceMintza(nom: "Test", adresse: "1 rue Test", horaires: "9–18", pratique: "Kaixo")
        try GestionProgression.basculerFavori(commerce, etat: &etat)
        verifier(etat.profils[0].favoris.contains(commerce.id), "Ajout favori")
        try GestionProgression.basculerFavori(commerce, etat: &etat)
        verifier(!etat.profils[0].favoris.contains(commerce.id), "Retrait favori")
        doitRefuser("Un apprenant ne soumet pas de commerce") { try GestionCommerces.soumettre(commerce, miseAJour: false, etat: &etat) }
        etat.profils[0].role = .commercant
        try GestionCommerces.soumettre(commerce, miseAJour: false, etat: &etat)
        verifier(etat.demandes.count == 1 && etat.demandes[0].commerce.proprietaire == apprenant.id, "Demande rattachée à son auteur")
        doitRefuser("Pas de doublon en attente") { try GestionCommerces.soumettre(commerce, miseAJour: false, etat: &etat) }
        let demandeID = etat.demandes[0].id
        doitRefuser("Un commerçant ne modère pas") { try GestionCommerces.moderer(demandeID, accepter: true, motif: "", etat: &etat) }
        etat.profils[0].role = .administrateur
        doitRefuser("Motif obligatoire au refus") { try GestionCommerces.moderer(demandeID, accepter: false, motif: " ", etat: &etat) }
        try GestionCommerces.moderer(demandeID, accepter: true, motif: "", etat: &etat)
        verifier(etat.commerces.contains { $0.id == commerce.id }, "Publication après validation")
        doitRefuser("Pas de seconde décision") { try GestionCommerces.moderer(demandeID, accepter: true, motif: "", etat: &etat) }
        try GestionProgression.basculerFavori(commerce, etat: &etat)
        try GestionCommerces.retirerCommerce(commerce.id, etat: &etat)
        verifier(!etat.profils[0].favoris.contains(commerce.id), "Retrait nettoie les favoris")
        var invalide = commerce; invalide.latitude = 0
        doitRefuser("Commerce hors du BAB") { try GestionCommerces.verifierCommerce(invalide) }
        let fichier = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("mintza-v1.json")
        defer { try? FileManager.default.removeItem(at: fichier.deletingLastPathComponent()) }
        let depot = DepotEtatJSON(fichier: fichier)
        try depot.enregistrer(etat)
        let relu = try depot.charger()
        verifier(relu.session == etat.session && relu.profils[0].id == apprenant.id, "Identité conservée après sauvegarde")
        verifier(relu.profils[0].scores == etat.profils[0].scores && relu.demandes.count == 1, "Progression et demandes conservées")
        let quiz = QuizViewModel(lecon: lecon)
        let resultats = ResultatsMemoire()
        quiz.avancer(magasin: resultats)
        verifier(quiz.index == 0 && !quiz.corrige, "Question sans réponse ne progresse pas")
        for question in lecon.questions {
            quiz.choisir(question.reponse)
            quiz.avancer(magasin: resultats)
            quiz.choisir((question.reponse + 1) % question.choix.count)
            verifier(quiz.selection == question.reponse, "Réponse verrouillée après correction")
            quiz.avancer(magasin: resultats)
        }
        verifier(quiz.termine && quiz.score == 5 && resultats.tentatives.count == 1, "Quiz terminé et enregistré une fois")
        quiz.enregistrer(magasin: resultats)
        verifier(resultats.tentatives.count == 1, "Sauvegarde idempotente")
        quiz.recommencer()
        verifier(!quiz.termine && quiz.score == 0 && quiz.selection == nil, "Nouvelle tentative vide")
        let json = #"{"idExo":1,"idLecon":1,"typeExo":"qcm","libelleExo":"Kaixo ?","contenuExo":{"choix":[{"id":"a","texte":"Bonjour"},{"id":"b","texte":"Merci"},{"id":"c","texte":"Non"}]},"reponseExo":{"choixId":"a"},"ordreExo":1}"#
        let exercice = try JSONDecoder().decode(ExerciceDistant.self, from: Data(json.utf8))
        try exercice.valider()
        let tentative = ExercicesViewModel(lecon: distante, exercices: [exercice])
        tentative.choisir("a"); tentative.avancer(magasin: resultats)
        verifier(tentative.bonneReponse && tentative.score == 1, "Correction QCM distant")
        tentative.choisir("b")
        verifier(tentative.choix == "a", "QCM verrouillé après correction")
        resultats.echouer = true
        tentative.avancer(magasin: resultats)
        verifier(tentative.termine && !tentative.sauvegarde && tentative.erreurSauvegarde != nil, "Erreur de sauvegarde visible sans perdre le résultat")
        resultats.echouer = false; tentative.enregistrer(magasin: resultats)
        verifier(tentative.sauvegarde && tentative.erreurSauvegarde == nil, "Sauvegarde réessayable")
        tentative.recommencer()
        verifier(tentative.score == 0 && tentative.choix == nil && !tentative.sauvegarde, "Nouvelle tentative distante vide")
        let carte = CarteViewModel()
        carte.recherche = "test"
        verifier(carte.resultats(commerces: [commerce], favoris: []).count == 1, "Recherche commerce")
        carte.favorisSeulement = true
        verifier(carte.resultats(commerces: [commerce], favoris: []).isEmpty, "Filtre favoris")
        verifier(carte.resultats(commerces: [commerce], favoris: [commerce.id]).count == 1, "Favori retrouvé")
        let service = CatalogueMemoire([distante])
        let catalogue = CatalogueViewModel(service: service)
        await catalogue.charger(); await catalogue.charger()
        verifier(service.appels == 1 && catalogue.lecons.count == 1, "Cache catalogue")
        service.echouer = true; await catalogue.charger(force: true)
        verifier(catalogue.erreur != nil && !catalogue.chargement && catalogue.lecons.count == 1, "Erreur réseau conserve le catalogue")
        service.echouer = false; await catalogue.charger(force: true)
        verifier(catalogue.erreur == nil && service.appels == 3, "Rechargement après erreur")
        let depotApercu = DepotEtatApercu()
        var donneesApercu = try depotApercu.charger()
        verifier(donneesApercu.session == donneesApercu.profils.first?.id, "Profil fictif du Canvas")
        donneesApercu.session = nil
        try depotApercu.enregistrer(donneesApercu)
        let apercuRelu = try depotApercu.charger()
        verifier(apercuRelu.session == nil, "Sauvegarde aperçu en mémoire")
        let coffreApercu = CoffreIdentifiantsApercu()
        try coffreApercu.enregistrer("test", pour: apprenant.id)
        let secretApercu = try coffreApercu.lire(pour: apprenant.id)
        verifier(secretApercu == "test", "Coffre aperçu en mémoire")
        let catalogueApercu = CatalogueApercu(url: racine.appendingPathComponent("Mintza/Mintza/Ressources/catalogue_apercu.json"))
        let leconsApercu = try await catalogueApercu.lecons()
        verifier(leconsApercu.count == 30, "Leçons Canvas disponibles sans réseau")
        for leconApercu in leconsApercu {
            let exercicesApercu = try await catalogueApercu.exercices(idLecon: leconApercu.id)
            verifier(!exercicesApercu.isEmpty, "Exercices Canvas disponibles sans réseau")
            for exerciceApercu in exercicesApercu {
                try exerciceApercu.valider()
                verifier(exerciceApercu.idLecon == leconApercu.id, "Exercice Canvas conforme au contrat")
            }
        }

        let contenuPositionnement = try Data(contentsOf: racine.appendingPathComponent("Mintza/Mintza/Ressources/positionnement.json"))
        let testPositionnement = try JSONDecoder().decode(TestPositionnement.self, from: contenuPositionnement)
        try testPositionnement.valider()
        verifier(testPositionnement.questions.count == 72, "72 questions, séparées du catalogue")
        for niveau in EvaluationPositionnement.niveaux {
            let groupe = testPositionnement.questions.filter { $0.niveau == niveau }
            verifier(groupe.count == 12, "Douze questions par niveau")
            for competence in CompetencePositionnement.allCases {
                verifier(groupe.filter { $0.competence == competence }.count == 3, "Trois variantes par compétence")
            }
        }
        for q in testPositionnement.questions {
            verifier(q.choix.count == 4 && q.choix.contains { $0.id == q.reponseID }, "Clé de correction et distracteurs présents")
            verifier(!q.explicationBasque.isEmpty && !q.objectif.isEmpty && q.validationPedagogique == "a_relire", "Objectif, explication et statut de relecture")
        }
        var banqueInvalide = try JSONSerialization.jsonObject(with: contenuPositionnement) as! [String: Any]
        var itemsInvalides = banqueInvalide["questions"] as! [[String: Any]]
        itemsInvalides[0]["reponseID"] = "introuvable"
        banqueInvalide["questions"] = itemsInvalides
        let mauvaiseBanque = try JSONDecoder().decode(TestPositionnement.self, from: JSONSerialization.data(withJSONObject: banqueInvalide))
        doitRefuser("Bonne réponse absente rejetée") { try mauvaiseBanque.valider() }
        itemsInvalides[0] = itemsInvalides[1]; banqueInvalide["questions"] = itemsInvalides
        let doublonBanque = try JSONDecoder().decode(TestPositionnement.self, from: JSONSerialization.data(withJSONObject: banqueInvalide))
        doitRefuser("Identifiants de banque uniques") { try doublonBanque.valider() }

        func parcourir(_ graine: UInt64 = 1, choix: (QuestionPositionnement, Int) -> String?) -> PositionnementViewModel {
            let vm = PositionnementViewModel(test: testPositionnement, graine: graine)
            vm.commencer()
            while let q = vm.question {
                precondition(vm.index < 48, "Test borné à 48 questions")
                let reponse = choix(q, vm.index)
                vm.selection = reponse
                vm.avancer(inconnue: reponse == nil)
            }
            precondition(vm.resultat != nil && vm.erreurSauvegarde == nil)
            return vm
        }
        let vmExcellent = parcourir { q, _ in q.reponseID }
        let excellent = vmExcellent.resultat!
        verifier(excellent.niveauRecommande == "C2" && excellent.niveauMaitrise == "C2", "Avancé : C2 étayé sur les compétences testées")
        verifier(excellent.totalQuestions == 36, "Confirmation obligatoire dès B2 même sans erreur")
        verifier(Set(vmExcellent.reponses.map(\.questionID)).count == 36, "Aucune répétition dans une tentative")
        let vmFausses = parcourir { q, _ in q.choix.first { $0.id != q.reponseID }!.id }
        verifier(vmFausses.index == 4 && vmFausses.resultat?.niveauMaitrise == nil, "Quatre réponses fausses : arrêt A1")
        for (rang, niveauCible) in EvaluationPositionnement.niveaux.enumerated() {
            let paliersAcquis = Array(EvaluationPositionnement.niveaux.prefix(rang))
            let vm = parcourir { q, _ in paliersAcquis.contains(q.niveau) ? q.reponseID : nil }
            verifier(vm.resultat?.niveauRecommande == niveauCible, "Premier palier non acquis conseillé")
            verifier(vm.resultat?.niveauMaitrise == paliersAcquis.last, "Dernier palier acquis distinct du conseillé")
        }
        let vmInconnues = parcourir { _, _ in nil }
        verifier(vmInconnues.resultat?.niveauRecommande == "A1" && vmInconnues.index == 4 && vmInconnues.resultat?.niveauMaitrise == nil,
                 "Débutant : arrêt après quatre inconnues, aucun C1-C2 présenté")
        let vmIntermediaire = parcourir { q, _ in ["A1", "A2"].contains(q.niveau) ? q.reponseID : nil }
        verifier(vmIntermediaire.resultat?.niveauRecommande == "B1" && vmIntermediaire.resultat?.niveauMaitrise == "A2" && vmIntermediaire.index == 12,
                 "Intermédiaire : deux niveaux étayés puis B1 à travailler")
        let vmApresA1 = parcourir { q, _ in q.niveau == "A1" ? q.reponseID : nil }
        let apresA1 = vmApresA1.resultat!
        let vmErreurIsolee = parcourir { q, index in index == 0 ? nil : q.reponseID }
        verifier(vmErreurIsolee.resultat?.niveauMaitrise == "C2" && vmErreurIsolee.index == 40,
                 "Une erreur isolée A1 déclenche une confirmation et ne bloque pas un avancé")
        let vmSix = parcourir { q, index in index < 2 ? nil : q.reponseID }
        verifier(vmSix.resultat?.niveauMaitrise == "C2", "Deux erreurs initiales compensées par les quatre confirmations")
        let vmTrouCompetence = parcourir { q, _ in q.niveau == "A1" && q.competence == .formes ? nil : q.reponseID }
        verifier(vmTrouCompetence.resultat?.scores["A1"] == 6 && vmTrouCompetence.resultat?.niveauMaitrise == nil,
                 "6/8 insuffisant si une compétence est entièrement échouée")
        let vmContradictoire = parcourir { q, _ in q.niveau == "B2" && q.difficulte == 2 ? nil : q.reponseID }
        verifier(vmContradictoire.resultat?.niveauRecommande == "B2" && vmContradictoire.resultat?.niveauMaitrise == "B1"
                 && vmContradictoire.resultat?.profilHeterogene == true, "Réponses contradictoires signalées sans diagnostic abusif")
        let vmMaximum = parcourir { q, _ in q.difficulte == 1 && q.competence == .formes ? nil : q.reponseID }
        verifier(vmMaximum.index == 48 && vmMaximum.resultat?.niveauMaitrise == "C2", "Parcours maximum : six paliers confirmés")

        var aleatoiresAvances = 0
        var longueurAvancee = 0
        for essai in 0..<1000 {
            var hasard = GenerateurPositionnement(graine: UInt64(essai + 5000))
            let vm = parcourir(UInt64(essai)) { q, _ in q.choix.randomElement(using: &hasard)!.id }
            if ["B2", "C1", "C2"].contains(vm.resultat!.niveauRecommande) { aleatoiresAvances += 1 }
        }
        for essai in 0..<100 {
            let vm = parcourir(UInt64(essai)) { q, _ in
                q.choix.max(by: { $0.texte.count < $1.texte.count })!.id
            }
            if ["B2", "C1", "C2"].contains(vm.resultat!.niveauRecommande) { longueurAvancee += 1 }
        }
        verifier(aleatoiresAvances < 10, "Régression : moins de 1 % des 1000 tirages aléatoires conseillent B2 ou plus")
        verifier(longueurAvancee < 5, "La réponse la plus longue ne donne pas systématiquement un niveau avancé")
        print("Positionnement : hasard B2+ \(aleatoiresAvances)/1000 ; stratégie longueur B2+ \(longueurAvancee)/100 (simulations de régression, pas un étalonnage).")
        let vmAutreTirage = parcourir(987) { q, _ in q.reponseID }
        verifier(vmAutreTirage.reponses.map(\.questionID) != vmExcellent.reponses.map(\.questionID), "Variantes renouvelées")
        let vmAttente = PositionnementViewModel(test: testPositionnement, graine: 42)
        vmAttente.commencer()
        vmAttente.avancer()
        verifier(vmAttente.index == 0, "Aucune progression sans réponse")
        vmAttente.selection = "inconnue"
        vmAttente.avancer()
        verifier(vmAttente.index == 0, "Option inexistante refusée")
        vmAttente.selection = vmAttente.question!.reponseID; vmAttente.avancer()
        doitRefuser("Pas de résultat prématuré") { _ = try EvaluationPositionnement.evaluer(test: testPositionnement, reponses: vmAttente.reponses) }
        doitRefuser("Doublon de réponse rejeté") { _ = try EvaluationPositionnement.etape(test: testPositionnement, reponses: vmAttente.reponses + vmAttente.reponses) }
        doitRefuser("Pas de saut direct C2") {
            let q = testPositionnement.questions.first { $0.niveau == "C2" }!
            _ = try EvaluationPositionnement.etape(test: testPositionnement, reponses: [ReponsePositionnement(questionID: q.id, choixID: q.reponseID)])
        }
        let vmB2 = PositionnementViewModel(test: testPositionnement, graine: 22)
        vmB2.commencer()
        for _ in 0..<16 { vmB2.selection = vmB2.question!.reponseID; vmB2.avancer() }
        verifier(vmB2.resultat == nil && vmB2.question?.niveau == "B2" && vmB2.confirmation, "Quatre bonnes réponses B2 ne suffisent pas")

        verifier(apprenant.doitFairePositionnement, "Nouveau compte local : test requis")
        let avantXP = BilanProgression(profil: etat.profils[0]).xp
        let brouillon = vmAttente.brouillon!
        try GestionProgression.sauvegarderPositionnement(brouillon, pour: apprenant.id, etat: &etat)
        verifier(etat.profils[0].doitFairePositionnement, "Interruption ne valide pas le positionnement")
        try depot.enregistrer(etat)
        let etatDisque = try depot.charger()
        verifier(etatDisque.profils[0].positionnementEnCours?.reponses.count == 1, "Brouillon réellement relu depuis le disque")
        let obstacle = fichier.deletingLastPathComponent().appendingPathComponent("obstacle")
        try Data("fichier non répertoire".utf8).write(to: obstacle)
        let depotBloque = DepotEtatJSON(fichier: obstacle.appendingPathComponent("mintza-v1.json"))
        doitRefuser("Erreur réelle de stockage propagée") { try depotBloque.enregistrer(etat) }
        let encoreLisible = try depot.charger()
        verifier(encoreLisible.profils[0].positionnementEnCours?.reponses.count == 1, "Échec dans un autre emplacement préserve la sauvegarde existante")
        let etatRepris = try JSONDecoder().decode(EtatMintza.self, from: JSONEncoder().encode(etat))
        let vmRepris = PositionnementViewModel(test: testPositionnement, graine: 999)
        verifier(vmRepris.reprendre(etatRepris.profils[0].positionnementEnCours!), "Brouillon JSON repris")
        verifier(vmRepris.question?.id == vmAttente.question?.id
                 && vmRepris.choixAffiches.map(\.id) == vmAttente.choixAffiches.map(\.id), "Même prochaine question et même ordre après interruption")
        while let q = vmRepris.question { vmRepris.selection = q.reponseID; vmRepris.avancer() }
        verifier(vmRepris.resultat?.niveauMaitrise == "C2", "Reprise poursuit le calcul correctement")
        let ancienBrouillon = BrouillonPositionnement(versionTest: "version-supprimee", graine: 1, reponses: [], date: Date())
        verifier(!PositionnementViewModel(test: testPositionnement).reprendre(ancienBrouillon), "Version de brouillon incompatible ignorée")
        let corrompu = BrouillonPositionnement(versionTest: testPositionnement.version, graine: 42,
            reponses: [ReponsePositionnement(questionID: "absente", choixID: nil)], date: Date())
        verifier(!PositionnementViewModel(test: testPositionnement).reprendre(corrompu), "Brouillon corrompu refusé sans perdre le profil")
        doitRefuser("Brouillon interdit dans un autre compte") { try GestionProgression.sauvegarderPositionnement(brouillon, pour: UUID(), etat: &etat) }
        try GestionProgression.enregistrerPositionnement(apresA1, pour: apprenant.id, etat: &etat)
        verifier(etat.profils[0].niveauConseille == "A2" && !etat.profils[0].doitFairePositionnement
                 && etat.profils[0].positionnementEnCours == nil, "Résultat enregistré, brouillon effacé, niveau conseillé utilisé")
        verifier(BilanProgression(profil: etat.profils[0]).xp == avantXP, "Aucun XP artificiel")
        doitRefuser("Résultat interdit dans un autre compte") { try GestionProgression.enregistrerPositionnement(excellent, pour: UUID(), etat: &etat) }
        var ancienObjet = try JSONSerialization.jsonObject(with: JSONEncoder().encode(apprenant)) as! [String: Any]
        for cle in ["positionnementRequis", "positionnement", "positionnementEnCours"] { ancienObjet.removeValue(forKey: cle) }
        let ancienProfil = try JSONDecoder().decode(ProfilMintza.self, from: JSONSerialization.data(withJSONObject: ancienObjet))
        verifier(!ancienProfil.doitFairePositionnement && ancienProfil.niveauConseille == "A1", "Ancien profil compatible sans test forcé")
        var ancienResultatObjet = try JSONSerialization.jsonObject(with: JSONEncoder().encode(apresA1)) as! [String: Any]
        for cle in ["niveauMaitrise", "questionsParNiveau", "profilHeterogene"] { ancienResultatObjet.removeValue(forKey: cle) }
        let ancienResultat = try JSONDecoder().decode(ResultatPositionnement.self, from: JSONSerialization.data(withJSONObject: ancienResultatObjet))
        verifier(ancienResultat.niveauRecommande == "A2" && ancienResultat.nombreQuestions(pour: "A1") == 4, "Ancien résultat fixe lisible")

        let ancienResultatRelu = try JSONDecoder().decode(ResultatPositionnement.self, from: JSONEncoder().encode(ancienResultat))
        verifier(ancienResultatRelu.versionTest == apresA1.versionTest && ancienResultatRelu.totalQuestions == apresA1.totalQuestions,
                 "Version et scores historiques non réinterprétés à la sauvegarde")
        let enregistrementPositionnement = PositionnementMemoire()
        enregistrementPositionnement.echouer = true
        vmAttente.sauvegarderBrouillon(pour: apprenant.id, dans: enregistrementPositionnement)
        verifier(vmAttente.erreurSauvegarde != nil && vmAttente.index == 1, "Échec du brouillon conserve les réponses en mémoire")
        enregistrementPositionnement.echouer = false
        vmAttente.sauvegarderBrouillon(pour: apprenant.id, dans: enregistrementPositionnement)
        verifier(vmAttente.erreurSauvegarde == nil && enregistrementPositionnement.brouillon?.reponses.count == 1, "Sauvegarde du brouillon réessayable")
        enregistrementPositionnement.echouer = true
        verifier(!vmExcellent.enregistrer(pour: apprenant.id, dans: enregistrementPositionnement) && vmExcellent.resultat != nil, "Échec final conserve le bilan")
        enregistrementPositionnement.echouer = false
        verifier(vmExcellent.enregistrer(pour: apprenant.id, dans: enregistrementPositionnement) && vmExcellent.brouillon == nil, "Nouvel essai final réussi sans recréer de brouillon")
        let vmDebutant = PositionnementViewModel(test: testPositionnement)
        vmDebutant.debuter()
        verifier(vmDebutant.resultat?.niveauRecommande == "A1" && vmDebutant.resultat?.debutant == true && vmDebutant.resultat?.niveauMaitrise == nil,
                 "Début explicite sans inventer une maîtrise")
        let apprentissage = ApprentissageViewModel()
        apprentissage.initialiserNiveau(profil: etat.profils[0])
        verifier(apprentissage.niveau == "A2", "Apprendre ouvre le niveau conseillé")
        apprentissage.niveau = "B2"; apprentissage.initialiserNiveau(profil: etat.profils[0])
        verifier(apprentissage.niveau == "B2", "Choix manuel du niveau conservé")
        let leconA2 = LeconDistante(idLecon: 42, titreLecon: "A2", niveauLecon: "A2", descriptionLecon: nil, ordreLecon: 1)
        verifier(AccueilViewModel().prochaineLecon(lecons: [distante, leconA2], profil: etat.profils[0])?.id == 42, "Accueil propose le bon niveau de leçon")
        let catalogueDonnees = try Data(contentsOf: racine.appendingPathComponent("serveur/sources/donnees_exemple/catalogue.json"))
        let catalogueObjet = try JSONSerialization.jsonObject(with: catalogueDonnees) as! [String: Any]
        let toutesLecons = catalogueObjet["lecons"] as! [[String: Any]]
        verifier(toutesLecons.count == 30, "Catalogue complet de 30 leçons")
        for niveau in EvaluationPositionnement.niveaux {
            verifier(toutesLecons.filter { $0["niveauLecon"] as? String == niveau }.count == 5, "Cinq leçons pour " + niveau)
        }
        verifier(!toutesLecons.contains { ($0["titreLecon"] as? String ?? "").hasPrefix("Découvrir les exercices") }, "Aucune leçon de découverte publiée")
        let tousExercices = catalogueObjet["exercices"] as! [[String: Any]]
        verifier(tousExercices.count == 204, "Catalogue complet de 204 exercices")
        for var objet in tousExercices {
            for cle in ["contenuExo", "reponseExo"] {
                objet[cle] = try JSONSerialization.jsonObject(with: Data((objet[cle] as! String).utf8))
            }
            let exercice = try JSONDecoder().decode(ExerciceDistant.self, from: JSONSerialization.data(withJSONObject: objet))
            try exercice.valider()
            verifier(exercice.explicationExo?.isEmpty == false, "Exercice avec correction et explication")
        }
        print("\(verifications) vérifications MVVM et métier réussies.")
    }
}
