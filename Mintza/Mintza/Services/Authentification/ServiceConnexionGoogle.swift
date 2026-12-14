import Foundation
import GoogleSignIn
import UIKit

private struct DefiConnexion: Decodable {
    let identifiant: String
    let nonce: String
}

@MainActor
final class ServiceConnexionGoogle {
    static func deconnecterGoogle() { GIDSignIn.sharedInstance.signOut() }
    private let api = APIConnexion()

    private func presenter() throws -> UIViewController {
        guard let fenetre = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })?.windows.first(where: \.isKeyWindow),
              var vue = fenetre.rootViewController else {
            throw ErreurMintza("Impossible d’ouvrir la connexion. Réessayez.")
        }
        while let presentee = vue.presentedViewController { vue = presentee }
        return vue
    }

    func connecterGoogle(associerA sessionExistante: SessionServeurMintza? = nil) async throws -> (session: SessionServeurMintza, profil: InformationsProfilGoogle?) {
        if let sessionExistante, sessionExistante.adresseAPI != (try ConfigurationConnexion.adresse()).absoluteString {
            throw ErreurMintza("Le serveur a changé. Reconnectez-vous.")
        }
        let client = try ConfigurationConnexion.valeur("GIDClientID")
        let serveur = try ConfigurationConnexion.valeur("GIDServerClientID")
        guard client.hasSuffix(".apps.googleusercontent.com"), serveur.hasSuffix(".apps.googleusercontent.com"),
              client != serveur, !client.contains(" "), !serveur.contains(" ") else {
            throw ErreurMintza("Les identifiants de connexion Google sont incomplets.")
        }
        let retour = client.split(separator: ".").reversed().joined(separator: ".")
        let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        guard types.contains(where: { ($0["CFBundleURLSchemes"] as? [String])?.contains(retour) == true }) else {
            throw ErreurMintza("Le retour de connexion Google n’est pas encore configuré.")
        }
        let defi: DefiConnexion = try await api.demander("auth-defi", corps: ["fournisseur": "google"])
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: client, serverClientID: serveur)
        let resultat = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter(), hint: nil, additionalScopes: nil, nonce: defi.nonce)
        guard let jeton = resultat.user.idToken?.tokenString else { throw ErreurMintza("Google n’a pas fourni de preuve de connexion.") }
        // La session est créée uniquement après vérification du jeton par le serveur.
        let route = sessionExistante == nil ? "auth-google" : "auth-associer-google"
        var session: SessionServeurMintza = try await api.demander(route,
            corps: ["jeton": jeton, "defi": defi.identifiant], jeton: sessionExistante?.jeton)
        session.adresseAPI = try ConfigurationConnexion.adresse().absoluteString
        let profil = resultat.user.profile.map {
            InformationsProfilGoogle(prenom: $0.givenName ?? ($0.familyName == nil ? $0.name : nil), nom: $0.familyName)
        }
        return (session, profil)
    }

    private func terminer(fournisseur: String, jeton: String, defi: DefiConnexion) async throws -> SessionServeurMintza {
        var session: SessionServeurMintza = try await api.demander("auth-" + fournisseur, corps: ["jeton": jeton, "defi": defi.identifiant])
        session.adresseAPI = try ConfigurationConnexion.adresse().absoluteString
        return session
    }

    static func estAnnulation(_ erreur: Error) -> Bool {
        let erreur = erreur as NSError
        // Le SDK déclare kGIDSignInErrorCodeCanceled = -5.
        return (erreur.domain == kGIDSignInErrorDomain && erreur.code == -5)
            || (erreur.domain == NSURLErrorDomain && erreur.code == NSURLErrorCancelled)
    }
}
