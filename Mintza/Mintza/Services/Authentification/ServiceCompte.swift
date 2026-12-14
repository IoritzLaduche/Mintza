import Foundation

@MainActor
struct ServiceCompte: CompteService {
    private let api = APIConnexion()
    private func localiser(_ session: SessionServeurMintza) throws -> SessionServeurMintza {
        var session = session; session.adresseAPI = try ConfigurationConnexion.adresse().absoluteString; return session
    }
    func inscrire(prenom: String, nom: String, email: String, motDePasse: String, role: String) async throws -> SessionServeurMintza {
        try localiser(await api.demander("auth-inscription", corps: ["prenom": prenom, "nom": nom, "email": email, "motDePasse": motDePasse, "role": role]))
    }
    func connecter(email: String, motDePasse: String) async throws -> SessionServeurMintza {
        try localiser(await api.demander("auth-connexion", corps: ["email": email, "motDePasse": motDePasse]))
    }
    func verifier(_ session: SessionServeurMintza) async throws -> ProfilServeurMintza { try await api.verifier(session) }
    func deconnecter(_ session: SessionServeurMintza) async throws { try await api.deconnecter(session) }
    private func verifierAdresse(_ session: SessionServeurMintza) throws {
        guard session.adresseAPI == (try ConfigurationConnexion.adresse()).absoluteString else {
            throw ErreurConnexionDistante(message: "Le serveur a changé. Reconnectez-vous.", statut: 401)
        }
    }
    func synchroniser(_ session: SessionServeurMintza, operations: [OperationSynchronisation]) async throws -> EtatCompteServeur {
        try verifierAdresse(session)
        struct Envoi: Encodable { let operations: [OperationSynchronisation] }
        return try await api.envoyer("compte-synchroniser", corps: Envoi(operations: operations), jeton: session.jeton)
    }
    func changerMotDePasse(_ session: SessionServeurMintza, ancien: String, nouveau: String, avecGoogle: Bool) async throws -> ProfilServeurMintza {
        try verifierAdresse(session)
        return try await api.demander("auth-mot-de-passe", corps: ["ancienMotDePasse": ancien, "motDePasse": nouveau, "avecGoogle": avecGoogle ? "oui" : "non"], jeton: session.jeton)
    }
}

@MainActor
struct CoffreSessionSysteme: CoffreSessions {
    func lire() throws -> SessionServeurMintza? { try CoffreSessionMintza.lire() }
    func enregistrer(_ session: SessionServeurMintza) throws { try CoffreSessionMintza.enregistrer(session) }
    func effacer() throws { try CoffreSessionMintza.effacer() }
}
