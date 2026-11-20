import Foundation
import Combine

@MainActor
final class ModifierProfilViewModel: ObservableObject {
    @Published var prenom: String
    @Published var nom: String
    @Published var objectif: Int
    @Published var erreur: String?

    init(profil: ProfilMintza) {
        prenom = profil.prenom; nom = profil.nom; objectif = profil.objectif
    }
    func enregistrer(magasin: SessionViewModel) -> Bool {
        do {
            try magasin.modifierProfil(prenom: prenom, nom: nom, objectif: objectif)
            return true
        } catch { erreur = error.localizedDescription; return false }
    }

}
