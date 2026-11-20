import Foundation
import Combine

@MainActor
final class ProgressionViewModel: ObservableObject {
    @Published var erreur: String?
    func joursActifs(profil: ProfilMintza?) -> Int { profil?.activites.filter { $0.value > 0 }.count ?? 0 }
    func changerObjectif(_ valeur: Int, profil: ProfilMintza, magasin: SessionViewModel) {
        do { try magasin.modifierProfil(prenom: profil.prenom, nom: profil.nom, objectif: valeur) }
        catch { erreur = error.localizedDescription }
    }
    func leconsTerminees(_ lecons: [LeconDistante], profil: ProfilMintza?) -> [LeconDistante] {
        lecons.filter { profil?.resultatsDistants?[String($0.id)] != nil }
    }
}
