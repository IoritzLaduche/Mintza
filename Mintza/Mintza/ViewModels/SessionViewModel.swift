import Foundation
import Combine

@MainActor
final class SessionViewModel: ObservableObject, EnregistrementProgression, ConservationPositionnement {
    @Published private(set) var etat: EtatMintza
    @Published var erreurStockage: String?
    let estApercu: Bool
    private let depot: any DepotEtatMintza
    private let coffre: any CoffreIdentifiants
    private let comptes: any CompteService
    private let sessions: any CoffreSessions
    @Published private(set) var synchronisationEnCours = false
    @Published private(set) var erreurSynchronisation: String?
    private var operationsEnCours: Set<UUID> = []
    private var synchronisationPlanifiee: Task<Void, Never>?
    private var lectureValide = true
    private var verificationSession = false
    private var generationSession = 0

    init(fichier: URL? = nil, coffre: (any CoffreIdentifiants)? = nil, depot: (any DepotEtatMintza)? = nil, apercu: Bool = false, comptes: (any CompteService)? = nil, sessions: (any CoffreSessions)? = nil) {
        self.estApercu = apercu
        self.comptes = comptes ?? ServiceCompte()
        self.sessions = sessions ?? CoffreSessionSysteme()
        let fichierV2 = URL.documentsDirectory.appendingPathComponent("mintza-v2.json")
        self.depot = depot ?? DepotEtatJSON(fichier: fichier ?? fichierV2)
        self.coffre = coffre ?? TrousseauMintza()
        do {
            if !apercu && fichier == nil && depot == nil && !FileManager.default.fileExists(atPath: fichierV2.path) {
                // Réinitialisation autorisée des anciens comptes, une fois lors du passage en v2.
                try TrousseauMintza.effacerAnciensComptes()
                try self.sessions.effacer()
                let ancien = URL.documentsDirectory.appendingPathComponent("mintza-v1.json")
                if FileManager.default.fileExists(atPath: ancien.path) { try FileManager.default.removeItem(at: ancien) }
                try self.depot.enregistrer(EtatMintza())
            }
            etat = try self.depot.charger()
        } catch {
            etat = EtatMintza()
            lectureValide = false
            erreurStockage = "Les données locales ne peuvent pas être lues. Elles sont conservées sans modification. \(error.localizedDescription)"
        }
    }

    var profil: ProfilMintza? { etat.profils.first { $0.id == etat.session } }
    var accesConnecte: Bool { profil.map { !$0.demonstration } ?? false }
    var peutGererCommerces: Bool { profil?.role == .commercant || estAdmin }
    var estAdmin: Bool { profil?.role == .administrateur }
    var mesDemandes: [DemandeMintza] { etat.demandes.filter { $0.auteur == profil?.id }.sorted { $0.date > $1.date } }
    var mesCommerces: [CommerceMintza] { etat.commerces.filter { $0.proprietaire == profil?.id && profil != nil } }
    private var bilan: BilanProgression { BilanProgression(profil: profil) }
    var nombreLeconsTerminees: Int { bilan.nombreLeconsTerminees }
    var sansFaute: Bool { bilan.sansFaute }
    var xp: Int { bilan.xp }
    var activiteDuJour: Int { profil?.activites[Self.cleJour()] ?? 0 }
    static func cleJour(_ date: Date = Date()) -> String { CalendrierActivite.cleJour(date) }

    private func enregistrer(_ nouvelEtat: EtatMintza) throws {
        guard lectureValide else { throw ErreurMintza("Sauvegarde désactivée pour préserver les données illisibles. Consultez le guide du projet.") }
        try depot.enregistrer(nouvelEtat)
        etat = nouvelEtat
        if !synchronisationEnCours { planifierSynchronisation() }
    }

    func inscrire(prenom: String, nom: String, email: String, motDePasse: String, role: RoleMintza) async throws {
        guard !estApercu else { throw ErreurMintza("Lancez l’application pour vous connecter.") }
        _ = try ReglesCompte.creer(prenom: prenom, nom: nom, email: email, motDePasse: motDePasse, role: role, profils: [])
        generationSession += 1; let generation = generationSession
        let session = try await comptes.inscrire(prenom: prenom, nom: nom, email: email, motDePasse: motDePasse,
            role: role == .commercant ? "commercant" : "apprenant")
        guard generation == generationSession else { try? await comptes.deconnecter(session); return }
        try ouvrirSessionDistante(session)
        await synchroniser()
    }

    func connecter(email: String, motDePasse: String) async throws {
        guard !estApercu else { throw ErreurMintza("Lancez l’application pour vous connecter.") }
        generationSession += 1; let generation = generationSession
        let session = try await comptes.connecter(email: email, motDePasse: motDePasse)
        guard generation == generationSession else { try? await comptes.deconnecter(session); return }
        try ouvrirSessionDistante(session)
        await synchroniser()
    }

    /// Accès explicite aux trois rôles du MVP, sans simuler une authentification distante.
    func ouvrirDemo(_ role: RoleMintza) throws {
        generationSession += 1
        var copie = etat
        if let compte = copie.profils.first(where: { $0.demonstration && $0.role == role }) {
            copie.session = compte.id
        } else {
            let compte = ProfilMintza(prenom: "Démo", nom: role.rawValue, email: "", role: role, demonstration: true)
            copie.profils.append(compte)
            copie.session = compte.id
        }
        try enregistrer(copie)
    }

    func ouvrirSessionDistante(_ session: SessionServeurMintza, informationsGoogle: InformationsProfilGoogle? = nil) throws {
        guard !estApercu else { return }
        guard session.expiration > Date().timeIntervalSince1970,
              session.profil.idUtilisateur > 0, session.profil.versionComptes == 2, session.adresseAPI != nil else {
            throw ErreurMintza("Session invalide. Reconnectez-vous.")
        }
        let role: RoleMintza
        switch session.profil.roleUtilisateur {
        case "apprenant": role = .apprenant
        case "commercant": role = .commercant
        case "administrateur": role = .administrateur
        default: throw ErreurMintza("Le serveur a renvoyé un rôle inconnu.")
        }
        var copie = etat
        let id: UUID
        if let index = copie.profils.firstIndex(where: {
            $0.idServeur == session.profil.idUtilisateur && $0.adresseServeur == session.adresseAPI
        }) {
            copie.profils[index].role = role
            copie.profils[index].email = session.profil.email ?? ""
            copie.profils[index].aMotDePasse = session.profil.aMotDePasse
            copie.profils[index].googleLie = session.profil.googleLie
            // Compléter uniquement le profil par défaut créé avant la récupération des noms.
            if copie.profils[index].prenom == "Apprenant" && copie.profils[index].nom.isEmpty,
               let informationsGoogle, informationsGoogle.prenom != nil || informationsGoogle.nom != nil {
                copie.profils[index].prenom = informationsGoogle.prenom ?? copie.profils[index].prenom
                copie.profils[index].nom = informationsGoogle.nom ?? ""
            }
            id = copie.profils[index].id
        } else {
            var profil = ProfilMintza(prenom: session.profil.prenom ?? informationsGoogle?.prenom ?? session.profil.pseudo,
                                      nom: session.profil.nom ?? informationsGoogle?.nom ?? "",
                                      email: session.profil.email ?? "", role: role)
            profil.positionnementRequis = session.profil.positionnementRequis ?? false
            profil.aMotDePasse = session.profil.aMotDePasse
            profil.googleLie = session.profil.googleLie
            profil.idServeur = session.profil.idUtilisateur
            profil.adresseServeur = session.adresseAPI
            copie.profils.append(profil)
            id = profil.id
        }
        copie.session = id
        try sessions.enregistrer(session)
        do { try enregistrer(copie) }
        catch {
            try? sessions.effacer()
            Task { try? await comptes.deconnecter(session) }
            throw error
        }
        generationSession += 1
    }

    func restaurerSessionDistante() async {
        guard !estApercu else { return }
        guard !verificationSession, profil == nil || profil?.idServeur != nil else { return }
        verificationSession = true
        let generation = generationSession
        defer { verificationSession = false }
        do {
            guard var session = try sessions.lire() else { return }
            guard session.expiration > Date().timeIntervalSince1970 else {
                try deconnecter()
                return
            }
            // Le profil JSON local ne suffit jamais à authentifier une session distante.
            session.profil = try await comptes.verifier(session)
            guard generation == generationSession else { return }
            try ouvrirSessionDistante(session)
            await synchroniser()
        } catch {
            guard generation == generationSession else { return }
            if (error as? ErreurConnexionDistante)?.statut == 401 { try? deconnecter() }
            else { erreurSynchronisation = "La synchronisation est en attente. Vérifiez le réseau UPPA ou le VPN." }
        }
    }

    func deconnecter() throws {
        if estApercu {
            var copie = etat
            copie.session = nil
            try enregistrer(copie)
            return
        }
        let session = try sessions.lire()
        try sessions.effacer()
        generationSession += 1
        synchronisationPlanifiee?.cancel(); synchronisationPlanifiee = nil
        erreurSynchronisation = nil
        var copie = etat
        copie.session = nil
        try enregistrer(copie)
        ServiceConnexionGoogle.deconnecterGoogle()
        // La fermeture locale fonctionne aussi hors ligne ; le jeton serveur expire sous 24 h.
        if let session { Task { try? await comptes.deconnecter(session) } }
    }

    func sauvegarderPositionnement(_ brouillon: BrouillonPositionnement, pour profilID: UUID) throws {
        var copie = etat
        try GestionProgression.sauvegarderPositionnement(brouillon, pour: profilID, etat: &copie)
        try enregistrer(copie)
    }

    func effacerBrouillonPositionnement(pour profilID: UUID) throws {
        var copie = etat
        try GestionProgression.effacerBrouillonPositionnement(pour: profilID, etat: &copie)
        try enregistrer(copie)
    }

    func enregistrerPositionnement(_ resultat: ResultatPositionnement, pour profilID: UUID) throws {
        var copie = etat
        try GestionProgression.enregistrerPositionnement(resultat, pour: profilID, etat: &copie)
        var o = OperationSynchronisation(type: "positionnement"); o.positionnement = resultat
        try ajouter(o, dans: &copie)
        try enregistrer(copie)
    }

    func modifierProfil(prenom: String, nom: String, objectif: Int) throws {
        var copie = etat
        try GestionProgression.modifierProfil(prenom: prenom, nom: nom, objectif: objectif, etat: &copie)
        var o = OperationSynchronisation(type: "profil"); o.prenom = prenom; o.nom = nom; o.objectif = objectif
        try ajouter(o, dans: &copie)
        try enregistrer(copie)
    }

    func terminer(_ lecon: LeconMintza, score: Int) throws {
        var copie = etat
        try GestionProgression.terminer(lecon, score: score, etat: &copie)
        var o = OperationSynchronisation(type: "locale"); o.leconLocale = lecon.id; o.score = score; o.jour = Self.cleJour()
        try ajouter(o, dans: &copie)
        try enregistrer(copie)
    }

    // La sauvegarde locale atomique contient le résultat et l’opération à envoyer.
    func terminer(_ lecon: LeconDistante, score: Int, total: Int) throws {
        var copie = etat
        try GestionProgression.terminer(lecon, score: score, total: total, etat: &copie)
        var o = OperationSynchronisation(type: "lecon"); o.leconID = lecon.id; o.score = score; o.total = total
        o.versionContenu = lecon.versionContenu ?? 1; o.jour = Self.cleJour()
        try ajouter(o, dans: &copie)
        try enregistrer(copie)
    }

    func basculerFavori(_ commerce: CommerceMintza) throws {
        var copie = etat
        try GestionProgression.basculerFavori(commerce, etat: &copie)
        try enregistrer(copie)
    }

    func soumettre(_ commerce: CommerceMintza, miseAJour: Bool) throws {
        var copie = etat
        try GestionCommerces.soumettre(commerce, miseAJour: miseAJour, etat: &copie)
        try enregistrer(copie)
    }

    func moderer(_ id: UUID, accepter: Bool, motif: String) throws {
        var copie = etat
        try GestionCommerces.moderer(id, accepter: accepter, motif: motif, etat: &copie)
        try enregistrer(copie)
    }

    func modifierCommerce(_ commerce: CommerceMintza) throws {
        var copie = etat
        try GestionCommerces.modifierCommerce(commerce, etat: &copie)
        try enregistrer(copie)
    }

    func retirerCommerce(_ id: UUID) throws {
        var copie = etat
        try GestionCommerces.retirerCommerce(id, etat: &copie)
        try enregistrer(copie)
    }
    var nombreModificationsEnAttente: Int { profil?.operationsEnAttente?.count ?? 0 }
    var nombreConflits: Int { profil?.refusSynchronisation?.count ?? 0 }

    private func ajouter(_ operation: OperationSynchronisation, dans copie: inout EtatMintza) throws {
        guard let index = copie.profils.firstIndex(where: { $0.id == copie.session && $0.idServeur != nil && !$0.demonstration }) else { return }
        var o = operation; o.baseRevision = copie.profils[index].revisionServeur ?? 0
        if ["profil", "positionnement"].contains(o.type) {
            copie.profils[index].operationsEnAttente?.removeAll { $0.type == o.type && !operationsEnCours.contains($0.id) }
            let restants = Set(copie.profils[index].operationsEnAttente?.map(\.id) ?? [])
            copie.profils[index].refusSynchronisation?.removeAll { !restants.contains($0.id) }
        }
        guard (copie.profils[index].operationsEnAttente?.count ?? 0) < 1000 else {
            throw ErreurMintza("Synchronisez vos progrès avant de continuer.")
        }
        if copie.profils[index].operationsEnAttente == nil { copie.profils[index].operationsEnAttente = [] }
        copie.profils[index].operationsEnAttente?.append(o)
    }
    private func planifierSynchronisation() {
        guard !estApercu, !synchronisationEnCours, synchronisationPlanifiee == nil,
              let profil, profil.idServeur != nil, nombreModificationsEnAttente > nombreConflits else { return }
        synchronisationPlanifiee = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            guard let self else { return }
            self.synchronisationPlanifiee = nil
            await self.synchroniser()
        }
    }
    func synchroniser() async {
        guard !estApercu, !synchronisationEnCours, let cible = profil, let idServeur = cible.idServeur else { return }
        let generation = generationSession
        synchronisationEnCours = true
        defer { synchronisationEnCours = false; operationsEnCours = [] }
        do {
            guard let session = try sessions.lire(), session.profil.idUtilisateur == idServeur,
                  session.adresseAPI == cible.adresseServeur, session.expiration > Date().timeIntervalSince1970 else {
                throw ErreurConnexionDistante(message: "Session expirée. Reconnectez-vous.", statut: 401)
            }
            for _ in 0..<100 {
                guard generation == generationSession, profil?.id == cible.id else { return }
                let refusees = Set(profil?.refusSynchronisation?.map(\.id) ?? [])
                let lot = Array((profil?.operationsEnAttente ?? []).filter { !refusees.contains($0.id) }.prefix(10))
                operationsEnCours = Set(lot.map(\.id))
                let reponse = try await comptes.synchroniser(session, operations: lot)
                try Task.checkCancellation()
                guard generation == generationSession, profil?.id == cible.id else { return }
                guard reponse.profil.idUtilisateur == idServeur else { throw ErreurMintza("Les données reçues ne correspondent pas au compte connecté.") }
                var copie = etat
                guard let i = copie.profils.firstIndex(where: { $0.id == cible.id }) else { return }
                let anciensRefus = copie.profils[i].refusSynchronisation ?? []
                FusionSynchronisation.appliquer(reponse, au: &copie.profils[i])
                let restants = Set(copie.profils[i].operationsEnAttente?.map(\.id) ?? [])
                let nouveauxIDs = Set(reponse.refusees.map(\.id))
                copie.profils[i].refusSynchronisation = reponse.refusees + anciensRefus.filter { restants.contains($0.id) && !nouveauxIDs.contains($0.id) }
                try enregistrer(copie)
                erreurSynchronisation = profil?.refusSynchronisation?.first?.message
                if lot.isEmpty || (profil?.operationsEnAttente?.count ?? 0) <= (profil?.refusSynchronisation?.count ?? 0) { return }
            }
        } catch is CancellationError { }
        catch let e as URLError where e.code == .cancelled { }
        catch {
            guard generation == generationSession, profil?.id == cible.id else { return }
            erreurSynchronisation = error.localizedDescription
            if (error as? ErreurConnexionDistante)?.statut == 401 { try? deconnecter() }
        }
    }
    func renvoyerModificationsRefusees() throws {
        guard let i = etat.profils.firstIndex(where: { $0.id == etat.session }) else { return }
        var copie = etat
        let ids = Set(copie.profils[i].refusSynchronisation?.filter { $0.statut == 409 }.map(\.id) ?? [])
        let revision = copie.profils[i].revisionServeur ?? 0
        copie.profils[i].operationsEnAttente = copie.profils[i].operationsEnAttente?.map { op in
            var op = op
            if ids.contains(op.id) { op.baseRevision = revision }
            return op
        }
        copie.profils[i].refusSynchronisation?.removeAll { ids.contains($0.id) }
        try enregistrer(copie)
    }
    func ecarterModificationsRefusees() throws {
        guard let i = etat.profils.firstIndex(where: { $0.id == etat.session }) else { return }
        var copie = etat
        let ids = Set(copie.profils[i].refusSynchronisation?.map(\.id) ?? [])
        copie.profils[i].operationsEnAttente?.removeAll { ids.contains($0.id) }
        copie.profils[i].refusSynchronisation = []
        try enregistrer(copie)
        erreurSynchronisation = nil
    }
    func associerGoogle() async throws {
        guard !estApercu else { throw ErreurMintza("Lancez l’application pour vous connecter.") }
        guard let session = try sessions.lire(), let id = profil?.idServeur else { throw ErreurMintza("Reconnectez-vous.") }
        let generation = generationSession
        let r = try await ServiceConnexionGoogle().connecterGoogle(associerA: session)
        guard generation == generationSession, profil?.idServeur == id else { try? await comptes.deconnecter(r.session); return }
        try ouvrirSessionDistante(r.session, informationsGoogle: r.profil)
        await synchroniser()
    }
    func changerMotDePasse(ancien: String, nouveau: String, avecGoogle: Bool = false) async throws {
        guard !estApercu else { throw ErreurMintza("Lancez l’application pour vous connecter.") }
        if avecGoogle { try await associerGoogle() }
        guard var session = try sessions.lire(), let id = profil?.idServeur else { throw ErreurMintza("Reconnectez-vous.") }
        let generation = generationSession
        let distant = try await comptes.changerMotDePasse(session, ancien: ancien, nouveau: nouveau, avecGoogle: avecGoogle)
        guard generation == generationSession, profil?.idServeur == id else { return }
        session.profil = distant
        try sessions.enregistrer(session)
        var copie = etat
        if let i = copie.profils.firstIndex(where: { $0.id == copie.session }) { copie.profils[i].aMotDePasse = distant.aMotDePasse }
        try enregistrer(copie)
    }

}
