import Foundation

@MainActor
protocol CompteService {
    func inscrire(prenom: String, nom: String, email: String, motDePasse: String, role: String) async throws -> SessionServeurMintza
    func connecter(email: String, motDePasse: String) async throws -> SessionServeurMintza
    func verifier(_ session: SessionServeurMintza) async throws -> ProfilServeurMintza
    func deconnecter(_ session: SessionServeurMintza) async throws
    func synchroniser(_ session: SessionServeurMintza, operations: [OperationSynchronisation]) async throws -> EtatCompteServeur
    func changerMotDePasse(_ session: SessionServeurMintza, ancien: String, nouveau: String, avecGoogle: Bool) async throws -> ProfilServeurMintza
}

@MainActor
protocol CoffreSessions {
    func lire() throws -> SessionServeurMintza?
    func enregistrer(_ session: SessionServeurMintza) throws
    func effacer() throws
}
