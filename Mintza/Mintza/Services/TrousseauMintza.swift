import Foundation
import Security

protocol CoffreIdentifiants {
    func enregistrer(_ secret: String, pour id: UUID) throws
    func lire(pour id: UUID) throws -> String?
}

/// Les mots de passe du prototype restent dans le trousseau de cet appareil.
struct TrousseauMintza: CoffreIdentifiants {
    private func requete(_ id: UUID) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "mintza.comptes.locaux",
         kSecAttrAccount as String: id.uuidString]
    }
    func enregistrer(_ secret: String, pour id: UUID) throws {
        let attributs = [kSecValueData as String: Data(secret.utf8)]
        let resultat = SecItemUpdate(requete(id) as CFDictionary, attributs as CFDictionary)
        if resultat == errSecItemNotFound {
            var ajout = requete(id).merging(attributs) { _, valeur in valeur }
            ajout[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(ajout as CFDictionary, nil) == errSecSuccess else {
                throw ErreurMintza("Impossible d’enregistrer les identifiants dans le trousseau.")
            }
        } else if resultat != errSecSuccess {
            throw ErreurMintza("Le trousseau est indisponible. Réessayez après avoir déverrouillé l’appareil.")
        }
    }
    static func effacerAnciensComptes() throws {
        let q = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "mintza.comptes.locaux"] as [String: Any]
        let statut = SecItemDelete(q as CFDictionary)
        guard statut == errSecSuccess || statut == errSecItemNotFound else { throw ErreurMintza("Impossible de supprimer les anciens comptes locaux.") }
    }
    func lire(pour id: UUID) throws -> String? {
        var recherche = requete(id)
        recherche[kSecReturnData as String] = true
        recherche[kSecMatchLimit as String] = kSecMatchLimitOne
        var resultat: CFTypeRef?
        let statut = SecItemCopyMatching(recherche as CFDictionary, &resultat)
        if statut == errSecItemNotFound { return nil }
        guard statut == errSecSuccess, let donnees = resultat as? Data else {
            throw ErreurMintza("Impossible de lire les identifiants sur cet appareil.")
        }
        return String(data: donnees, encoding: .utf8)
    }
}

