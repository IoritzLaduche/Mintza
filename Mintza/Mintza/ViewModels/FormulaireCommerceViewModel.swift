import Foundation
import Combine

@MainActor
final class FormulaireCommerceViewModel: ObservableObject {
    @Published var commerce: CommerceMintza
    @Published var emplacementChoisi: Bool
    @Published var erreur: String?
    @Published var envoye = false

    init(commerce: CommerceMintza? = nil) {
        self.commerce = commerce ?? CommerceMintza()
        emplacementChoisi = commerce != nil
    }
    func choisirEmplacement(latitude: Double, longitude: Double) {
        commerce.latitude = latitude
        commerce.longitude = longitude
        emplacementChoisi = true
    }
    func envoyer(magasin: SessionViewModel, miseAJour: Bool, modificationAdmin: Bool) {
        guard emplacementChoisi else { erreur = "Choisissez un emplacement sur la carte."; return }
        do {
            if modificationAdmin { try magasin.modifierCommerce(commerce) }
            else { try magasin.soumettre(commerce, miseAJour: miseAJour) }
            envoye = true
        } catch { erreur = error.localizedDescription }
    }
}
