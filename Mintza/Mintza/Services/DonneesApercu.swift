import Foundation

/// Dépendances locales du Canvas : aucun appel à la VM, aucun fichier ni mot de passe réel.
final class DepotEtatApercu: DepotEtatMintza {
    private var etat: EtatMintza
    init() {
        var etat = EtatMintza()
        let profil = ProfilMintza(prenom: "Ane", nom: "Mintza", email: "apercu@mintza.invalid", role: .apprenant)
        etat.profils = [profil]
        etat.session = profil.id
        self.etat = etat
    }
    func charger() throws -> EtatMintza { etat }
    func enregistrer(_ etat: EtatMintza) throws { self.etat = etat }
}

final class CoffreIdentifiantsApercu: CoffreIdentifiants {
    private var secrets: [UUID: String] = [:]
    func enregistrer(_ secret: String, pour id: UUID) throws { secrets[id] = secret }
    func lire(pour id: UUID) throws -> String? { secrets[id] }
}

private struct CatalogueApercuDonnees: Decodable {
    let lecons: [LeconDistante]
    let exercices: [ExerciceDistant]
}

struct CatalogueApercu: CatalogueService {
    private let donnees: Result<CatalogueApercuDonnees, Error>

    init(url: URL? = nil) {
        donnees = Result {
            guard let fichier = url ?? Bundle.main.url(forResource: "catalogue_apercu", withExtension: "json") else {
                throw ErreurCatalogue(message: "Le format des données reçues ne correspond pas à celui de l’application.")
            }
            return try JSONDecoder().decode(CatalogueApercuDonnees.self, from: Data(contentsOf: fichier))
        }
    }
    func lecons() async throws -> [LeconDistante] {
        try donnees.get().lecons.sorted { ($0.ordreLecon, $0.id) < ($1.ordreLecon, $1.id) }
    }
    func exercices(idLecon: Int) async throws -> [ExerciceDistant] {
        try donnees.get().exercices.filter { $0.idLecon == idLecon }.sorted { $0.ordreExo < $1.ordreExo }
    }
}
