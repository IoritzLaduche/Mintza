import Foundation

final class ReglesCompte {
    static func emailValide(_ email: String) -> Bool {
        email.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil
    }

    static func creer(prenom: String, nom: String, email: String, motDePasse: String, role: RoleMintza, profils: [ProfilMintza]) throws -> ProfilMintza {
        let adresse = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let prenom = prenom.trimmingCharacters(in: .whitespacesAndNewlines)
        let nom = nom.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prenom.isEmpty, !nom.isEmpty, emailValide(adresse) else { throw ErreurMintza("Renseignez votre prénom, votre nom et une adresse e-mail valide.") }
        guard motDePasse.count >= 8 else { throw ErreurMintza("Le mot de passe doit contenir au moins 8 caractères.") }
        guard role != .administrateur else { throw ErreurMintza("Ce rôle ne peut pas être créé par inscription.") }
        guard !profils.contains(where: { $0.email == adresse }) else { throw ErreurMintza("Un compte utilise déjà cette adresse sur cet appareil.") }
        var profil = ProfilMintza(prenom: prenom, nom: nom, email: adresse, role: role)
        profil.positionnementRequis = true
        return profil
    }
}
