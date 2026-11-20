import Foundation
import Combine

@MainActor
final class AdministrationViewModel: ObservableObject {
    @Published var filtre: StatutDemande = .attente
    @Published var erreur: String?
    func demandes(etat: EtatMintza) -> [DemandeMintza] { etat.demandes.filter { $0.statut == filtre }.sorted { $0.date > $1.date } }
    func retirer(_ commerce: CommerceMintza, magasin: SessionViewModel) {
        do { try magasin.retirerCommerce(commerce.id) } catch { erreur = error.localizedDescription }
    }

    func nombreEnAttente(etat: EtatMintza) -> Int { etat.demandes.filter { $0.statut == .attente }.count }
}
