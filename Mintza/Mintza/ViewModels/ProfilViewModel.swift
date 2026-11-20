import Foundation
import Combine

@MainActor
final class ProfilViewModel: ObservableObject {
    @Published var erreur: String?
    func deconnecter(magasin: SessionViewModel) {
        do { try magasin.deconnecter() } catch { erreur = error.localizedDescription }
    }
    func favoris(etat: EtatMintza, profil: ProfilMintza?) -> [CommerceMintza] {
        etat.commerces.filter { profil?.favoris.contains($0.id) == true }
    }

}
