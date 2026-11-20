import Foundation
import Combine

@MainActor
final class SessionViewModel: ObservableObject, EnregistrementProgression, ConservationPositionnement {
    @Published private(set) var etat: EtatMintza
    @Published var erreurStockage: String?
    let estApercu: Bool
    private let depot: any DepotEtatMintza
    private let coffre: any CoffreIdentifiants
    private var lectureValide = true
    private var verificationSession = false
    private var generationSession = 0

    init(fichier: URL? = nil, coffre: (any CoffreIdentifiants)? = nil, depot: (any DepotEtatMintza)? = nil, apercu: Bool = false) {
        self.estApercu = apercu
        self.depot = depot ?? DepotEtatJSON(fichier: fichier ?? URL.documentsDirectory.appendingPathComponent("mintza-v1.json"))
        self.coffre = coffre ?? TrousseauMintza()
        do {
            etat = try self.depot.charger()
            if etat.profils.first(where: { $0.id == etat.session })?.idServeur != nil { etat.session = nil }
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
    }

    func inscrire(prenom: String, nom: String, email: String, motDePasse: String, role: RoleMintza) throws {
        generationSession += 1
        let nouveau = try ReglesCompte.creer(prenom: prenom, nom: nom, email: email, motDePasse: motDePasse, role: role, profils: etat.profils)
        try coffre.enregistrer(motDePasse, pour: nouveau.id)
        var copie = etat
        copie.profils.append(nouveau)
        copie.session = nouveau.id
        try enregistrer(copie)
    }

    func connecter(email: String, motDePasse: String) throws {
        generationSession += 1
        let adresse = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let compte = etat.profils.first(where: { $0.email == adresse && !$0.demonstration }),
              try coffre.lire(pour: compte.id) == motDePasse else { throw ErreurMintza("Adresse e-mail ou mot de passe incorrect.") }
        var copie = etat
        copie.session = compte.id
        try enregistrer(copie)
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
              session.profil.idUtilisateur > 0, session.adresseAPI != nil else {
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
            // Compléter uniquement le profil par défaut créé avant la récupération des noms.
            if copie.profils[index].prenom == "Apprenant" && copie.profils[index].nom.isEmpty,
               let informationsGoogle, informationsGoogle.prenom != nil || informationsGoogle.nom != nil {
                copie.profils[index].prenom = informationsGoogle.prenom ?? copie.profils[index].prenom
                copie.profils[index].nom = informationsGoogle.nom ?? ""
            }
            id = copie.profils[index].id
        } else {
            var profil = ProfilMintza(prenom: informationsGoogle?.prenom ?? session.profil.pseudo,
                                      nom: informationsGoogle?.nom ?? "",
                                      email: session.profil.email ?? "", role: role)
            profil.positionnementRequis = true
            profil.idServeur = session.profil.idUtilisateur
            profil.adresseServeur = session.adresseAPI
            copie.profils.append(profil)
            id = profil.id
        }
        copie.session = id
        try CoffreSessionMintza.enregistrer(session)
        do { try enregistrer(copie) }
        catch {
            try? CoffreSessionMintza.effacer()
            Task { try? await APIConnexion().deconnecter(session) }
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
            guard var session = try CoffreSessionMintza.lire() else { return }
            guard session.expiration > Date().timeIntervalSince1970 else {
                try deconnecter()
                return
            }
            // Le profil JSON local ne suffit jamais à authentifier une session distante.
            session.profil = try await APIConnexion().verifier(session)
            guard generation == generationSession else { return }
            try ouvrirSessionDistante(session)
        } catch {
            guard generation == generationSession else { return }
            if (error as? ErreurConnexionDistante)?.statut == 401 { try? deconnecter() }
            else if profil?.idServeur != nil {
                var copie = etat
                copie.session = nil
                try? enregistrer(copie)
            }
            erreurStockage = "Impossible de vérifier la connexion. \(error.localizedDescription)"
        }
    }

    func deconnecter() throws {
        if estApercu {
            var copie = etat
            copie.session = nil
            try enregistrer(copie)
            return
        }
        let session = try CoffreSessionMintza.lire()
        try CoffreSessionMintza.effacer()
        generationSession += 1
        var copie = etat
        copie.session = nil
        try enregistrer(copie)
        ServiceConnexionGoogle.deconnecterGoogle()
        // La fermeture locale fonctionne aussi hors ligne ; le jeton serveur expire sous 24 h.
        if let session { Task { try? await APIConnexion().deconnecter(session) } }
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
        try enregistrer(copie)
    }

    func modifierProfil(prenom: String, nom: String, objectif: Int) throws {
        var copie = etat
        try GestionProgression.modifierProfil(prenom: prenom, nom: nom, objectif: objectif, etat: &copie)
        try enregistrer(copie)
    }

    func terminer(_ lecon: LeconMintza, score: Int) throws {
        var copie = etat
        try GestionProgression.terminer(lecon, score: score, etat: &copie)
        try enregistrer(copie)
    }

    // Les profils du prototype sont locaux : aucune identité distante n’est inventée.
    func terminer(_ lecon: LeconDistante, score: Int, total: Int) throws {
        var copie = etat
        try GestionProgression.terminer(lecon, score: score, total: total, etat: &copie)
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
}
