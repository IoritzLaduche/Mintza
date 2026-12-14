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
    @Published private(set) var enCours = false
    var formulaireValide: Bool {
        !prenom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !nom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && ReglesCompte.emailValide(adresseEmail.trimmingCharacters(in: .whitespacesAndNewlines))
            && motDePasse.count >= 8 && confirmationMotDePasse == motDePasse
    }
    func inscrire(magasin: SessionViewModel) async -> Bool {
        guard formulaireValide, !enCours else { return false }
        enCours = true
        defer { enCours = false }
        do {
            try await magasin.inscrire(prenom: prenom, nom: nom, email: adresseEmail, motDePasse: motDePasse, role: role)
            motDePasse = ""; confirmationMotDePasse = ""
            return true
        } catch { erreur = error.localizedDescription; return false }
    }
}
