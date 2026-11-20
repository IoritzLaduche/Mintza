import Foundation
import Combine

@MainActor
final class ExercicesViewModel: ObservableObject {
    @Published private(set) var index = 0
    @Published private(set) var choix: String?
    @Published private(set) var valeur: Bool?
    @Published private(set) var paires: [String: String] = [:]
    @Published private(set) var gaucheActive: String?
    @Published private(set) var ordre: [String] = []
    @Published private(set) var corrige = false
    @Published private(set) var bonneReponse = false
    @Published private(set) var score = 0
    @Published private(set) var termine = false
    @Published private(set) var sauvegarde = false
    @Published var erreurSauvegarde: String?

    let lecon: LeconDistante
    let exercices: [ExerciceDistant]
    init(lecon: LeconDistante, exercices: [ExerciceDistant]) { self.lecon = lecon; self.exercices = exercices }
    var exercice: ExerciceDistant? { exercices.indices.contains(index) ? exercices[index] : nil }
    var reponseComplete: Bool {
        guard let exercice else { return false }
        switch exercice.typeExo {
        case .qcm, .phrase_trou, .dialogue, .comprehension_ecrite: return choix != nil
        case .vrai_faux: return valeur != nil
        case .association: return paires.count == exercice.contenuExo.gauche?.count
        case .ordre_mots: return ordre.count == exercice.contenuExo.mots?.count
        }
    }
    func avancer(magasin: any EnregistrementProgression) {
        guard let exercice else { return }
        if corrige {
            if index + 1 == exercices.count { termine = true; enregistrer(magasin: magasin) }
            else { index += 1; effacerReponse() }
        } else if reponseComplete {
            bonneReponse = exercice.estCorrect(choix: choix, valeur: valeur, paires: paires, ordre: ordre)
            if bonneReponse { score += 1 }
            corrige = true
        }
    }
    func effacerReponse() {
        choix = nil; valeur = nil; paires = [:]; gaucheActive = nil; ordre = []
        corrige = false; bonneReponse = false
    }
    func enregistrer(magasin: any EnregistrementProgression) {
        guard !sauvegarde else { return }
        do {
            try magasin.terminer(lecon, score: score, total: exercices.count)
            sauvegarde = true; erreurSauvegarde = nil
        } catch { erreurSauvegarde = error.localizedDescription }
    }
    func associer(_ droite: String) {
        guard !corrige, let gaucheActive else { return }
        paires = paires.filter { $0.value != droite && $0.key != gaucheActive }
        paires[gaucheActive] = droite
        self.gaucheActive = nil
    }
    func effacerAssociations() { guard !corrige else { return }; paires = [:]; gaucheActive = nil }
    func recommencer() {
        index = 0; score = 0; termine = false; sauvegarde = false; erreurSauvegarde = nil; effacerReponse()
    }

    func choisir(_ id: String) { guard !corrige else { return }; choix = id }
    func choisirValeur(_ reponse: Bool) { guard !corrige else { return }; valeur = reponse }
    func activerGauche(_ id: String) { guard !corrige else { return }; gaucheActive = id }
    func retirerMot(_ id: String) { guard !corrige else { return }; ordre.removeAll { $0 == id } }
    func ajouterMot(_ id: String) { guard !corrige, !ordre.contains(id) else { return }; ordre.append(id) }
    func effacerOrdre() { guard !corrige else { return }; ordre = [] }
    func motsDisponibles(_ exercice: ExerciceDistant) -> [ElementExercice] {
        (exercice.contenuExo.mots ?? []).filter { !ordre.contains($0.id) }
    }
    func correspondant(_ id: String, exercice: ExerciceDistant) -> ElementExercice? {
        guard let droite = paires[id] else { return nil }
        return exercice.contenuExo.droite?.first { $0.id == droite }
    }
}
