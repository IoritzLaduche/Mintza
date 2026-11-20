import Foundation
import Security

enum CoffreSessionMintza {
    private static var requete: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "mintza.session.serveur",
         kSecAttrAccount as String: "session-active"]
    }

    static func lire() throws -> SessionServeurMintza? {
        var recherche = requete
        recherche[kSecReturnData as String] = true
        recherche[kSecMatchLimit as String] = kSecMatchLimitOne
        var resultat: CFTypeRef?
        let statut = SecItemCopyMatching(recherche as CFDictionary, &resultat)
        if statut == errSecItemNotFound { return nil }
        guard statut == errSecSuccess, let donnees = resultat as? Data else {
            throw ErreurMintza("Impossible de lire la session. Déverrouillez l’iPhone et réessayez.")
        }
        return try JSONDecoder().decode(SessionServeurMintza.self, from: donnees)
    }

    static func enregistrer(_ session: SessionServeurMintza) throws {
        let donnees = try JSONEncoder().encode(session)
        let attributs = [kSecValueData as String: donnees]
        var statut = SecItemUpdate(requete as CFDictionary, attributs as CFDictionary)
        if statut == errSecItemNotFound {
            var ajout = requete.merging(attributs) { _, nouveau in nouveau }
            ajout[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            statut = SecItemAdd(ajout as CFDictionary, nil)
        }
        guard statut == errSecSuccess else { throw ErreurMintza("Impossible de conserver la session sur cet appareil.") }
    }

    static func effacer() throws {
        let statut = SecItemDelete(requete as CFDictionary)
        guard statut == errSecSuccess || statut == errSecItemNotFound else {
            throw ErreurMintza("Impossible de fermer la session sur cet appareil.")
        }
    }
}
