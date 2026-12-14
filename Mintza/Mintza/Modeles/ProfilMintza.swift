import Foundation

enum RoleMintza: String, Codable, CaseIterable, Identifiable {
    case apprenant = "Apprenant", commercant = "Commerçant", administrateur = "Administrateur"
    var id: String { rawValue }
}

struct ProfilMintza: Codable, Identifiable {
    var id = UUID()
    var prenom: String
    var nom: String
    var email: String
    var role: RoleMintza
    var idServeur: Int?
    var adresseServeur: String?
    // Optionnels pour lire les sauvegardes créées avant le positionnement.
    var positionnementRequis: Bool?
    var positionnement: ResultatPositionnement?
    var positionnementEnCours: BrouillonPositionnement?
    var niveauConseille: String { positionnement?.niveauRecommande ?? "A1" }
    var doitFairePositionnement: Bool { positionnementRequis == true && positionnement == nil }
    var demonstration = false
    var aMotDePasse: Bool?
    var googleLie: Bool?
    var revisionServeur: Int?
    var operationsEnAttente: [OperationSynchronisation]?
    var refusSynchronisation: [RefusSynchronisation]?
    var scoresOraux: [String: Int]?
    var objectif = 1
    var scores: [String: Int] = [:]
    var resultatsDistants: [String: ResultatLeconDistante]?
    var activites: [String: Int] = [:]
    var favoris: Set<UUID> = []
    var nomComplet: String { [prenom, nom].filter { !$0.isEmpty }.joined(separator: " ") }
    var initiales: String { String(prenom.prefix(1) + nom.prefix(1)).uppercased() }
}
