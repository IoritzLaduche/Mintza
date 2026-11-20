import Foundation
import Combine

@MainActor
final class QuizViewModel: ObservableObject {
    @Published private(set) var index = 0
    @Published private(set) var selection: Int?
    @Published private(set) var corrige = false
    @Published private(set) var score = 0
    @Published private(set) var termine = false
    @Published private(set) var sauvegarde = false
    @Published var erreur: String?

    let lecon: LeconMintza
    init(lecon: LeconMintza) { self.lecon = lecon }
    func avancer(magasin: any EnregistrementProgression) {
        guard lecon.questions.indices.contains(index) else { return }
        if corrige {
            if index + 1 == lecon.questions.count { termine = true; enregistrer(magasin: magasin) }
            else { index += 1; selection = nil; corrige = false }
        } else if let selection {
            if selection == lecon.questions[index].reponse { score += 1 }
            corrige = true
        }
    }
    func enregistrer(magasin: any EnregistrementProgression) {
        guard !sauvegarde else { return }
        do { try magasin.terminer(lecon, score: score); sauvegarde = true; erreur = nil }
        catch { erreur = error.localizedDescription }
    }
    func recommencer() { index = 0; selection = nil; corrige = false; score = 0; termine = false; sauvegarde = false; erreur = nil }

    func choisir(_ index: Int) { guard !corrige else { return }; selection = index }
}
