import Foundation

private final class RedirectionOraleRefusee: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void) { completionHandler(nil) }
}

@MainActor
final class ServiceRepetitionOrale: RepetitionOraleService {
    let adresseAPI: URL
    private let session: URLSession
    private struct SessionOrale: Decodable { let jeton: String }
    private struct Message: Decodable { let erreur: String }

    init(adresse: URL? = nil, session: URLSession? = nil) {
        adresseAPI = adresse ?? ((try? ConfigurationConnexion.adresse())
            ?? URL(string: "https://10.3.16.227/api/index.php")!)
        if let session { self.session = session }
        else {
            let c = URLSessionConfiguration.ephemeral
            c.timeoutIntervalForRequest = 40
            c.timeoutIntervalForResource = 45
            c.httpShouldSetCookies = true
            c.httpCookieAcceptPolicy = .always
            self.session = URLSession(configuration: c, delegate: RedirectionOraleRefusee(), delegateQueue: nil)
        }
    }

    deinit { session.invalidateAndCancel() }

    private func requete(_ route: String, idLecon: Int? = nil) throws -> URLRequest {
        guard adresseAPI.scheme == "https", var url = URLComponents(url: adresseAPI, resolvingAgainstBaseURL: false) else {
            throw ErreurMintza("La connexion vocale nécessite HTTPS.")
        }
        url.queryItems = [URLQueryItem(name: "route", value: route)]
        if let idLecon { url.queryItems?.append(URLQueryItem(name: "idLecon", value: String(idLecon))) }
        guard let adresse = url.url else { throw ErreurMintza("La connexion vocale nécessite HTTPS.") }
        var r = URLRequest(url: adresse, cachePolicy: .reloadIgnoringLocalCacheData)
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        return r
    }

    private func envoyer<T: Decodable>(_ r: URLRequest) async throws -> T {
        do {
            let (data, response) = try await session.data(for: r)
            try Task.checkCancellation()
            guard let http = response as? HTTPURLResponse else { throw ErreurMintza("Le service vocal n’a pas répondu correctement.") }
            guard (200...299).contains(http.statusCode) else {
                let message = try? JSONDecoder().decode(Message.self, from: data).erreur
                throw ErreurMintza(message ?? "Le service vocal est momentanément indisponible.")
            }
            return try JSONDecoder().decode(T.self, from: data)
        } catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            if [.serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot,
                .serverCertificateNotYetValid, .secureConnectionFailed].contains(e.code) {
                throw ErreurMintza("Le certificat HTTPS du serveur vocal doit être reconnu par cet appareil.")
            }
            throw ErreurMintza("Impossible de joindre le service vocal. Vérifiez le Wi-Fi UPPA ou le VPN.")
        } catch is DecodingError {
            throw ErreurMintza("Le service vocal n’a pas répondu correctement.")
        }
    }

    func exercices(idLecon: Int) async throws -> [ExerciceRepetitionOrale] {
        let liste: [ExerciceRepetitionOrale] = try await envoyer(requete("oral-exercices", idLecon: idLecon))
        guard Set(liste.map(\.id)).count == liste.count,
              liste.allSatisfy({ $0.idLecon == idLecon }) else {
            throw ErreurMintza("Le contenu de cet exercice oral est indisponible.")
        }
        for e in liste { _ = try e.adresseAudio(depuis: adresseAPI) }
        return liste
    }

    func transcrire(_ audio: Data, exercice: ExerciceRepetitionOrale) async throws -> ResultatRepetitionOrale {
        guard !audio.isEmpty, audio.count <= 2 * 1024 * 1024 else { throw ErreurMintza("Le fichier audio est trop volumineux.") }
        guard let sessionCompte = try CoffreSessionMintza.lire(), sessionCompte.adresseAPI == adresseAPI.absoluteString,
              sessionCompte.expiration > Date().timeIntervalSince1970 else {
            throw ErreurMintza("Reconnectez-vous pour envoyer votre enregistrement.")
        }
        let defi: SessionOrale = try await envoyer(requete("oral-session"))
        try Task.checkCancellation()
        var r = try requete("oral-transcrire")
        r.httpMethod = "POST"
        r.setValue(defi.jeton, forHTTPHeaderField: "X-Mintza-CSRF")
        r.setValue("Bearer \(sessionCompte.jeton)", forHTTPHeaderField: "Authorization")
        let frontiere = "Mintza-" + UUID().uuidString
        r.setValue("multipart/form-data; boundary=\(frontiere)", forHTTPHeaderField: "Content-Type")
        var data = Data()
        data.append(Data("--\(frontiere)\r\nContent-Disposition: form-data; name=\"exercice\"\r\n\r\n\(exercice.cleContenu)\r\n".utf8))
        data.append(Data("--\(frontiere)\r\nContent-Disposition: form-data; name=\"audio\"; filename=\"repetition.wav\"\r\nContent-Type: audio/wav\r\n\r\n".utf8))
        data.append(audio)
        data.append(Data("\r\n--\(frontiere)--\r\n".utf8))
        r.httpBody = data
        return try await envoyer(r)
    }
}
