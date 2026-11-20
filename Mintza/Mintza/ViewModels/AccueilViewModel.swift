import Foundation
import Combine

@MainActor
final class AccueilViewModel: ObservableObject {
    func prochaineLecon(lecons: [LeconDistante], profil: ProfilMintza?) -> LeconDistante? {
        let adaptees = lecons.filter { $0.niveauLecon == (profil?.niveauConseille ?? "A1") }
        return adaptees.first { profil?.resultatsDistants?[String($0.id)] == nil } ?? adaptees.first ?? lecons.first
    }
    func prochaineLeconLocale(profil: ProfilMintza?) -> LeconMintza? {
        LeconMintza.toutes.first { profil?.scores[$0.id] == nil } ?? LeconMintza.toutes.first
    }

}
