import Foundation
import Combine

@MainActor
final class ModerationViewModel: ObservableObject {
    @Published var motif = ""
    @Published var erreur: String?
    func traiter(demandeID: UUID, accepter: Bool, magasin: SessionViewModel) {
        do { try magasin.moderer(demandeID, accepter: accepter, motif: motif) }
        catch { erreur = error.localizedDescription }
    }
    func demande(id: UUID, etat: EtatMintza, estAdmin: Bool) -> DemandeMintza? {
        guard estAdmin else { return nil }
        return etat.demandes.first { $0.id == id }
    }
}
