import Foundation

protocol CatalogueService {
    func lecons() async throws -> [LeconDistante]
    func exercices(idLecon: Int) async throws -> [ExerciceDistant]
}

private struct MessageServeur: Decodable { let erreur: String }

struct ServiceCatalogue: CatalogueService {
    // Adresse de l’API uniquement : aucun identifiant MariaDB dans l’application.
    static let adresseVM = URL(string: "https://10.3.16.227/api/index.php")!
    let adresse: URL
    let session: URLSession

    init(adresse: URL? = nil, session: URLSession? = nil) {
        self.adresse = adresse ?? ((try? ConfigurationConnexion.adresse()) ?? ServiceCatalogue.adresseVM)
        if let session { self.session = session }
        else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 20
            configuration.timeoutIntervalForResource = 30
            self.session = URLSession(configuration: configuration)
        }
    }

    func lecons() async throws -> [LeconDistante] {
        let lecons: [LeconDistante] = try await lire(route: "lecons")
        guard Set(lecons.map(\.id)).count == lecons.count,
              lecons.allSatisfy({ $0.id > 0 && ["A1", "A2", "B1", "B2", "C1", "C2"].contains($0.niveauLecon) }) else {
            throw ErreurCatalogue(message: "La liste des leçons reçue est invalide.")
        }
        return lecons.sorted { ($0.ordreLecon, $0.id) < ($1.ordreLecon, $1.id) }
    }

    func exercices(idLecon: Int) async throws -> [ExerciceDistant] {
        let exercices: [ExerciceDistant] = try await lire(route: "exercices", parametres: [URLQueryItem(name: "idLecon", value: String(idLecon))])
        guard Set(exercices.map(\.id)).count == exercices.count,
              exercices.allSatisfy({ $0.idLecon == idLecon }) else {
            throw ErreurCatalogue(message: "Les exercices reçus ne correspondent pas à cette leçon.")
        }
        for exercice in exercices { try exercice.valider() }
        return exercices.sorted { ($0.ordreExo, $0.id) < ($1.ordreExo, $1.id) }
    }

    private func lire<T: Decodable>(route: String, parametres: [URLQueryItem] = []) async throws -> T {
        guard var composants = URLComponents(url: adresse, resolvingAgainstBaseURL: false) else {
            throw ErreurCatalogue(message: "L’adresse du serveur est invalide.")
        }
        composants.queryItems = [URLQueryItem(name: "route", value: route)] + parametres
        guard let url = composants.url else { throw ErreurCatalogue(message: "L’adresse du serveur est invalide.") }
        var requete = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        requete.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (donnees, reponse) = try await session.data(for: requete)
            try Task.checkCancellation()
            guard let http = reponse as? HTTPURLResponse else {
                throw ErreurCatalogue(message: "Le serveur n’a pas fourni de réponse HTTP.")
            }
            guard (200...299).contains(http.statusCode) else {
                let detail = try? JSONDecoder().decode(MessageServeur.self, from: donnees).erreur
                throw ErreurCatalogue(message: detail ?? "Le serveur a répondu avec l’erreur \(http.statusCode).")
            }
            return try JSONDecoder().decode(T.self, from: donnees)
        } catch let erreur as URLError {
            if erreur.code == .cancelled { throw CancellationError() }
            throw ErreurCatalogue(message: "Impossible de joindre Mintza. Vérifiez l’accès au Wi-Fi de la fac ou au VPN, ainsi que l’autorisation Réseau local dans les réglages de l’iPhone.")
        } catch is DecodingError {
            throw ErreurCatalogue(message: "Le format des données reçues ne correspond pas à celui de l’application.")
        }
    }
}

