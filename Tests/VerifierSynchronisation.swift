import Foundation

// Le SDK Google n’est pas chargé dans ces tests macOS et aucun trousseau réel n’est utilisé.
@MainActor
final class ServiceConnexionGoogle {
    static func deconnecterGoogle() {}
    func connecterGoogle(associerA: SessionServeurMintza? = nil) async throws -> (session: SessionServeurMintza, profil: InformationsProfilGoogle?) {
        throw ErreurMintza("Google doit être testé dans l’application.")
    }
}
private final class DepotCompteMemoire: DepotEtatMintza {
    var etat = EtatMintza()
    var echec = false
    func charger() throws -> EtatMintza { etat }
    func enregistrer(_ etat: EtatMintza) throws { if echec { throw ErreurMintza("Disque indisponible") }; self.etat = etat }
}
@MainActor
private final class SessionCompteMemoire: CoffreSessions {
    var valeur: SessionServeurMintza?
    func lire() throws -> SessionServeurMintza? { valeur }
    func enregistrer(_ session: SessionServeurMintza) throws { valeur = session }
    func effacer() throws { valeur = nil }
}
@MainActor
private final class ServeurCompteMemoire: CompteService {
    var profil = ProfilServeurMintza(idUtilisateur: 42, pseudo: "Ane", email: "ane@example.com", roleUtilisateur: "apprenant", prenom: "Ane", nom: "Iriarte", objectif: 1, aMotDePasse: true, googleLie: true, versionComptes: 2, positionnementRequis: false)
    var progression = ProgressionServeur(scores: [:], resultatsDistants: [:], activites: [:], scoresOraux: [:], positionnement: nil)
    var revision = 0
    var erreur: Error?
    var suspendre = false
    var attente: CheckedContinuation<EtatCompteServeur, Error>?
    var derniereRequete: [OperationSynchronisation] = []
    var refus: [RefusSynchronisation] = []
    var identifiantRetour: Int?
    var session: SessionServeurMintza { SessionServeurMintza(jeton: "test", expiration: Date().addingTimeInterval(3600).timeIntervalSince1970, profil: profil, adresseAPI: "https://mintza.example/api/index.php") }
    func inscrire(prenom: String, nom: String, email: String, motDePasse: String, role: String) async throws -> SessionServeurMintza { session }
    func connecter(email: String, motDePasse: String) async throws -> SessionServeurMintza { session }
    func verifier(_ session: SessionServeurMintza) async throws -> ProfilServeurMintza { profil }
    func deconnecter(_ session: SessionServeurMintza) async throws {}
    func changerMotDePasse(_ session: SessionServeurMintza, ancien: String, nouveau: String, avecGoogle: Bool) async throws -> ProfilServeurMintza { profil }
    func reponse(_ operations: [OperationSynchronisation]) -> EtatCompteServeur {
        var p = profil
        if let identifiantRetour { p = ProfilServeurMintza(idUtilisateur: identifiantRetour, pseudo: p.pseudo, email: p.email, roleUtilisateur: p.roleUtilisateur) }
        let refusees = Set(refus.map(\.id))
        return EtatCompteServeur(revision: revision, profil: p, progression: progression,
            acceptees: operations.filter { !refusees.contains($0.id) }.map(\.id), refusees: refus)
    }
    func synchroniser(_ session: SessionServeurMintza, operations: [OperationSynchronisation]) async throws -> EtatCompteServeur {
        derniereRequete = operations
        if let erreur { throw erreur }
        if suspendre { return try await withCheckedThrowingContinuation { attente = $0 } }
        return reponse(operations)
    }
}

@MainActor
func verifierSynchronisation() async throws -> Int {
    var n = 0
    func v(_ b: Bool, _ texte: String) { precondition(b, texte); n += 1 }
    let depot = DepotCompteMemoire(), coffre = SessionCompteMemoire(), serveur = ServeurCompteMemoire()
    let vm = SessionViewModel(depot: depot, comptes: serveur, sessions: coffre)
    try await vm.connecter(email: "ane@example.com", motDePasse: "mot-de-passe")
    v(vm.profil?.idServeur == 42 && vm.accesConnecte, "La connexion classique ouvre un compte serveur")
    let idLocal = vm.profil!.id
    try vm.ouvrirSessionDistante(serveur.session)
    v(vm.profil?.id == idLocal && vm.etat.profils.count == 1, "Google et mot de passe n’ajoutent pas deux profils")
    let lecon = LeconDistante(idLecon: 1001, titreLecon: "Test", niveauLecon: "A1", descriptionLecon: nil, ordreLecon: 1)
    serveur.erreur = ErreurMintza("Réseau indisponible")
    try vm.terminer(lecon, score: 2, total: 3)
    v(vm.nombreModificationsEnAttente == 1 && depot.etat.profils[0].resultatsDistants?["1001"]?.bonnesReponses == 2,
      "Résultat et opération persistés ensemble avant l’envoi")
    await vm.synchroniser()
    v(vm.nombreModificationsEnAttente == 1 && vm.erreurSynchronisation != nil, "Panne réseau : tentative conservée")
    let secondeInstance = SessionViewModel(depot: depot, comptes: serveur, sessions: coffre)
    v(secondeInstance.nombreModificationsEnAttente == 1, "La file d’attente survit au redémarrage")
    serveur.erreur = nil; serveur.revision = 1
    serveur.progression = ProgressionServeur(scores: [:], resultatsDistants: ["1001": ResultatLeconDistante(bonnesReponses: 2,total: 3)], activites: ["2026-12-14": 1], scoresOraux: [:], positionnement: nil)
    await vm.synchroniser()
    v(vm.nombreModificationsEnAttente == 0 && vm.profil?.resultatsDistants?["1001"]?.bonnesReponses == 2, "Accusé serveur supprime uniquement l’opération envoyée")
    v(vm.erreurSynchronisation == nil, "Réussite efface l’erreur réseau")
    serveur.suspendre = true
    try vm.terminer(lecon, score: 2, total: 3)
    let requete = Task { await vm.synchroniser() }
    while serveur.attente == nil { await Task.yield() }
    let envoyees = serveur.derniereRequete
    try vm.terminer(lecon, score: 3, total: 3)
    let retour = serveur.reponse(envoyees)
    serveur.progression = ProgressionServeur(scores: [:], resultatsDistants: ["1001": ResultatLeconDistante(bonnesReponses: 3,total: 3)], activites: ["2026-12-14": 3], scoresOraux: [:], positionnement: nil)
    serveur.suspendre = false; serveur.attente?.resume(returning: retour); serveur.attente = nil
    await requete.value
    v(vm.profil?.resultatsDistants?["1001"]?.bonnesReponses == 3 && vm.nombreModificationsEnAttente == 0,
      "Une modification créée pendant l’envoi n’est ni écrasée ni perdue")
    serveur.suspendre = true
    let tardive = Task { await vm.synchroniser() }
    while serveur.attente == nil { await Task.yield() }
    try vm.deconnecter()
    serveur.attente?.resume(returning: serveur.reponse([])); serveur.attente = nil; serveur.suspendre = false
    await tardive.value
    v(vm.profil == nil && coffre.valeur == nil, "Réponse tardive après déconnexion ignorée")
    try await vm.connecter(email: "ane@example.com", motDePasse: "mot-de-passe")
    serveur.erreur = ErreurMintza("Hors ligne")
    try vm.terminer(lecon, score: 3, total: 3)
    serveur.erreur = nil; depot.echec = true
    await vm.synchroniser()
    v(vm.nombreModificationsEnAttente == 1, "Échec de sauvegarde après accusé : opération conservée pour réessai idempotent")
    depot.echec = false
    await vm.synchroniser()
    v(vm.nombreModificationsEnAttente == 0, "Réessai après sauvegarde disponible")
    try vm.modifierProfil(prenom: "Autre",nom: "Nom",objectif: 2)
    let modification = vm.profil!.operationsEnAttente!.first!
    serveur.revision = 5
    serveur.refus = [RefusSynchronisation(id: modification.id, message: "Conflit de profil", statut: 409)]
    await vm.synchroniser()
    v(vm.nombreConflits == 1 && vm.profil?.prenom == "Ane", "Conflit : profil serveur présenté et modification préservée")
    await vm.synchroniser()
    v(vm.profil?.prenom == "Ane" && vm.nombreConflits == 1, "Une actualisation ne rejoue pas un ancien conflit")
    try vm.renvoyerModificationsRefusees()
    v(vm.profil?.operationsEnAttente?.first?.baseRevision == 5 && vm.nombreConflits == 0, "Renvoi explicite utilise la nouvelle révision")
    serveur.refus = []; serveur.profil.prenom = "Autre"
    await vm.synchroniser()
    v(vm.profil?.prenom == "Autre" && vm.nombreModificationsEnAttente == 0, "Modification renvoyée acceptée")
    try vm.terminer(lecon, score: 1, total: 99)
    let invalide = vm.profil!.operationsEnAttente!.first!
    serveur.refus = [RefusSynchronisation(id: invalide.id, message: "La leçon a changé", statut: 422)]
    await vm.synchroniser()
    v(vm.nombreConflits == 1, "Un résultat devenu incompatible est conservé comme refus explicite")
    try vm.ecarterModificationsRefusees()
    v(vm.nombreModificationsEnAttente == 0 && vm.profil?.resultatsDistants?["1001"]?.bonnesReponses == 3,
      "Abandon explicite retire seulement le refus et conserve le résultat serveur")
    serveur.refus = []
    serveur.identifiantRetour = 99
    await vm.synchroniser()
    v(vm.profil?.idServeur == 42, "Un état d’un autre compte n’est jamais appliqué")
    try vm.deconnecter()
    print("\(n) contrôles du coordinateur de synchronisation réussis.")
    return n
}
