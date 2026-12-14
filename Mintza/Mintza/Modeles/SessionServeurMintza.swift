import Foundation

struct ProfilServeurMintza: Codable, Sendable {
    let idUtilisateur: Int
    let pseudo: String
    let email: String?
    let roleUtilisateur: String
    var prenom: String?
    var nom: String?
    var objectif: Int?
    var aMotDePasse: Bool?
    var googleLie: Bool?
    var versionComptes: Int?
    var positionnementRequis: Bool?
}

struct SessionServeurMintza: Codable {
    let jeton: String
    let expiration: TimeInterval
    var profil: ProfilServeurMintza
    var adresseAPI: String?
}

struct InformationsProfilGoogle {
    let prenom: String?
    let nom: String?

    init(prenom: String?, nom: String?) {
        func nettoyer(_ valeur: String?) -> String? {
            guard let valeur = valeur?.trimmingCharacters(in: .whitespacesAndNewlines), !valeur.isEmpty else { return nil }
            return String(valeur.prefix(100))
        }
        self.prenom = nettoyer(prenom)
        self.nom = nettoyer(nom)
    }
}

