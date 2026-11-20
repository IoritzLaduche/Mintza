import Foundation
import Combine

@MainActor
final class InscriptionViewModel: ObservableObject {
    @Published var prenom = ""
    @Published var nom = ""
    @Published var adresseEmail = ""
    @Published var motDePasse = ""
    @Published var confirmationMotDePasse = ""
    @Published var role: RoleMintza = .apprenant
    @Published var erreur: String?
    var formulaireValide: Bool {
        !prenom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !nom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && ReglesCompte.emailValide(adresseEmail.trimmingCharacters(in: .whitespacesAndNewlines))
            && motDePasse.count >= 8 && confirmationMotDePasse == motDePasse
    }
    func inscrire(magasin: SessionViewModel) -> Bool {
        guard formulaireValide else { return false }
        do {
            try magasin.inscrire(prenom: prenom, nom: nom, email: adresseEmail, motDePasse: motDePasse, role: role)
            return true
        } catch { erreur = error.localizedDescription; return false }
    }
}
