import Foundation
import Combine

@MainActor
final class CommercantViewModel: ObservableObject {
    func demande(id: UUID, etat: EtatMintza, profil: ProfilMintza?) -> DemandeMintza? {
        etat.demandes.first { $0.id == id && ($0.auteur == profil?.id || profil?.role == .administrateur) }
    }
    func peutResoumettre(_ demande: DemandeMintza, etat: EtatMintza) -> Bool {
        demande.statut == .refusee && (!demande.miseAJour || etat.commerces.contains { $0.id == demande.commerce.id })
    }
    func peutGerer(profil: ProfilMintza?) -> Bool {
        profil?.role == .commercant || profil?.role == .administrateur
    }

}
