import Foundation
import Combine

@MainActor
final class ConnexionViewModel: ObservableObject {
    @Published var connexionEnCours = false
    @Published var adresseEmail = ""
    @Published var motDePasse = ""
    @Published var erreur: String?
    private let connexionExterne = ServiceConnexionGoogle()
    var formulaireValide: Bool {
        !adresseEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !motDePasse.isEmpty
    }
    func connecter(magasin: SessionViewModel) async {
        guard formulaireValide, !connexionEnCours else { return }
        connexionEnCours = true
        defer { connexionEnCours = false }
        do { try await magasin.connecter(email: adresseEmail, motDePasse: motDePasse); motDePasse = "" }
        catch { erreur = error.localizedDescription }
    }
    func connecterAvecGoogle(magasin: SessionViewModel) async {
        guard !connexionEnCours, !magasin.estApercu else { return }
        connexionEnCours = true
        defer { connexionEnCours = false }
        do {
            let resultat = try await connexionExterne.connecterGoogle()
            try magasin.ouvrirSessionDistante(resultat.session, informationsGoogle: resultat.profil)
            motDePasse = ""
            await magasin.synchroniser()
        } catch {
            if !ServiceConnexionGoogle.estAnnulation(error) { erreur = error.localizedDescription }
        }
    }
}
