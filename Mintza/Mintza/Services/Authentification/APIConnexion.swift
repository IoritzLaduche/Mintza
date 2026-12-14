import Foundation

// Aucune preuve d'identité ou session n'est envoyée à une autre URL après redirection.
private final class RefusRedirectionConnexion: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
                               willPerformHTTPRedirection response: HTTPURLResponse,
                               newRequest request: URLRequest,
                               completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

private struct MessageConnexionServeur: Decodable { let erreur: String }

struct APIConnexion {
    private static let reseau: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        configuration.httpShouldSetCookies = false
        return URLSession(configuration: configuration, delegate: RefusRedirectionConnexion(), delegateQueue: nil)
    }()

    func demander<T: Decodable>(_ route: String, corps: [String: String]? = nil, jeton: String? = nil) async throws -> T {
        try await demanderDonnees(route, corps: try corps.map { try JSONEncoder().encode($0) }, jeton: jeton)
    }

    func envoyer<T: Decodable, C: Encodable>(_ route: String, corps: C, jeton: String) async throws -> T {
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        return try await demanderDonnees(route, corps: encoder.encode(corps), jeton: jeton)
    }

    private func demanderDonnees<T: Decodable>(_ route: String, corps: Data?, jeton: String?) async throws -> T {
        let adresse = try ConfigurationConnexion.adresse()
        var composants = URLComponents(url: adresse, resolvingAgainstBaseURL: false)!
        composants.queryItems = [URLQueryItem(name: "route", value: route)]
        var requete = URLRequest(url: composants.url!)
        requete.httpMethod = corps == nil ? "GET" : "POST"
        requete.setValue("application/json", forHTTPHeaderField: "Accept")
        if let corps {
            requete.setValue("application/json", forHTTPHeaderField: "Content-Type")
            requete.httpBody = corps
        }
        if let jeton { requete.setValue("Bearer \(jeton)", forHTTPHeaderField: "Authorization") }
        let (donnees, reponse) = try await Self.reseau.data(for: requete)
        guard let http = reponse as? HTTPURLResponse else {
            throw ErreurConnexionDistante(message: "Le serveur n’a pas répondu correctement.")
        }
        guard (200...299).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(MessageConnexionServeur.self, from: donnees))?.erreur
            throw ErreurConnexionDistante(message: message ?? "Connexion impossible. Réessayez.", statut: http.statusCode)
        }
        return try JSONDecoder().decode(T.self, from: donnees)
    }

    func verifier(_ session: SessionServeurMintza) async throws -> ProfilServeurMintza {
        guard session.adresseAPI == (try ConfigurationConnexion.adresse()).absoluteString else {
            throw ErreurConnexionDistante(message: "Le serveur a changé. Reconnectez-vous.", statut: 401)
        }
        return try await demander("auth-session", jeton: session.jeton)
    }

    func deconnecter(_ session: SessionServeurMintza) async throws {
        guard session.adresseAPI == (try ConfigurationConnexion.adresse()).absoluteString else { return }
        let _: [String: String] = try await demander("auth-deconnexion", corps: [:], jeton: session.jeton)
    }
}

