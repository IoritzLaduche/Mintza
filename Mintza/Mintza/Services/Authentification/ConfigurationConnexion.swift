import Foundation

enum ConfigurationConnexion {
    static func valeur(_ cle: String) throws -> String {
        guard let valeur = Bundle.main.object(forInfoDictionaryKey: cle) as? String,
              !valeur.isEmpty, !valeur.contains("A_REMPLACER"), !valeur.contains("$(") else {
            throw ErreurConnexionDistante(message: "Ce mode de connexion n’est pas encore configuré.")
        }
        return valeur
    }

    static func adresse() throws -> URL {
        let valeur = try valeur("MintzaAuthURL")
        guard let url = URL(string: valeur), url.scheme == "https", url.host != nil,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else {
            throw ErreurConnexionDistante(message: "La connexion nécessite une adresse de serveur HTTPS valide.")
        }
        return url
    }
}
