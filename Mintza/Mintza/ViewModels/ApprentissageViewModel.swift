import Foundation
import Combine

@MainActor
final class ApprentissageViewModel: ObservableObject {
    @Published var niveau = "A1"
    private var niveauInitialise = false
    func initialiserNiveau(profil: ProfilMintza?) {
        guard !niveauInitialise else { return }
        niveau = profil?.niveauConseille ?? "A1"
        niveauInitialise = true
    }
    let niveaux = ["A1", "A2", "B1", "B2", "C1", "C2"]
    func lecons(_ catalogue: [LeconDistante]) -> [LeconDistante] { catalogue.filter { $0.niveauLecon == niveau } }
    func prochaineLocale(profil: ProfilMintza?) -> LeconMintza? {
        LeconMintza.toutes.first { profil?.scores[$0.id] == nil } ?? LeconMintza.toutes.first
    }

}
