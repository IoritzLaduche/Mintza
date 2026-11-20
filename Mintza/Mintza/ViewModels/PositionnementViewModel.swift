import Foundation
import Combine

@MainActor
final class PositionnementViewModel: ObservableObject {
    @Published private(set) var test: TestPositionnement?
    @Published private(set) var commence = false
    @Published private(set) var index = 0
    @Published private(set) var question: QuestionPositionnement?
    @Published private(set) var choixAffiches: [ChoixPositionnement] = []
    @Published private(set) var confirmation = false
    @Published var selection: String?
    @Published private(set) var resultat: ResultatPositionnement?
    @Published private(set) var erreurChargement: String?
    @Published var erreurSauvegarde: String?
    @Published private(set) var reponses: [ReponsePositionnement] = []
    private var graineInitiale: UInt64
    private var enregistre = false
    private var generateur: GenerateurPositionnement

    init(test: TestPositionnement? = nil, graine: UInt64 = UInt64.random(in: .min ... .max)) {
        graineInitiale = graine
        generateur = GenerateurPositionnement(graine: graine)
        do {
            let contenu = try test ?? TestPositionnement.charger()
            try contenu.valider()
            self.test = contenu
        } catch { erreurChargement = "Le test de positionnement est indisponible." }
    }

    func commencer() {
        guard test != nil, !commence else { return }
        commence = true
        preparerQuestion()
    }
    func debuter() { resultat = EvaluationPositionnement.debuter(); question = nil }

    func avancer(inconnue: Bool = false) {
        guard commence, resultat == nil, let question, inconnue || selection != nil else { return }
        guard inconnue || question.choix.contains(where: { $0.id == selection }) else { return }
        reponses.append(ReponsePositionnement(questionID: question.id, choixID: inconnue ? nil : selection))
        index = reponses.count
        selection = nil
        preparerQuestion()
    }

    private func preparerQuestion() {
        guard let test else { return }
        do {
            switch try EvaluationPositionnement.etape(test: test, reponses: reponses) {
            case .termine(let bilan):
                resultat = bilan; question = nil; choixAffiches = []
            case let .questions(niveau, doitConfirmer):
                confirmation = doitConfirmer
                let connues = Dictionary(uniqueKeysWithValues: test.questions.map { ($0.id, $0) })
                let difficulte = doitConfirmer ? 2 : 1
                let dejaVues = Set(reponses.compactMap { connues[$0.questionID] }
                    .filter { $0.niveau == niveau && $0.difficulte == difficulte }.map(\.competence))
                let disponibles = test.questions.filter {
                    $0.niveau == niveau && $0.difficulte == difficulte && !dejaVues.contains($0.competence)
                }
                guard let prochaine = disponibles.randomElement(using: &generateur) else {
                    throw ErreurMintza("Le test de positionnement est indisponible.")
                }
                question = prochaine
                choixAffiches = prochaine.choix.shuffled(using: &generateur)
            }
        } catch { erreurSauvegarde = error.localizedDescription }
    }


    var brouillon: BrouillonPositionnement? {
        guard commence, !enregistre, let test else { return nil }
        return BrouillonPositionnement(versionTest: test.version, graine: graineInitiale, reponses: reponses, date: Date())
    }

    @discardableResult
    func reprendre(_ brouillon: BrouillonPositionnement) -> Bool {
        guard !commence, let test, brouillon.versionTest == test.version,
              brouillon.reponses.count <= EvaluationPositionnement.maximumQuestions else { return false }
        let copie = PositionnementViewModel(test: test, graine: brouillon.graine)
        copie.commencer()
        for reponse in brouillon.reponses {
            guard copie.question?.id == reponse.questionID,
                  reponse.choixID == nil || copie.question?.choix.contains(where: { $0.id == reponse.choixID }) == true else { return false }
            copie.selection = reponse.choixID
            copie.avancer(inconnue: reponse.choixID == nil)
        }
        guard copie.erreurSauvegarde == nil else { return false }
        graineInitiale = brouillon.graine
        generateur = copie.generateur
        reponses = copie.reponses
        commence = true
        index = copie.index
        question = copie.question
        choixAffiches = copie.choixAffiches
        confirmation = copie.confirmation
        resultat = copie.resultat
        return true
    }

    func sauvegarderBrouillon(pour profilID: UUID, dans depot: any ConservationPositionnement) {
        guard let brouillon else { return }
        do { try depot.sauvegarderPositionnement(brouillon, pour: profilID); erreurSauvegarde = nil }
        catch { erreurSauvegarde = error.localizedDescription }
    }

    var corrections: [(question: QuestionPositionnement, reponse: ReponsePositionnement)] {
        guard let test, resultat != nil else { return [] }
        let banque = Dictionary(uniqueKeysWithValues: test.questions.map { ($0.id, $0) })
        return reponses.compactMap { reponse in banque[reponse.questionID].map { ($0, reponse) } }
    }

    func enregistrer(pour profilID: UUID, dans depot: any EnregistrementPositionnement) -> Bool {
        guard let resultat else { return false }
        do {
            try depot.enregistrerPositionnement(resultat, pour: profilID)
            erreurSauvegarde = nil
            enregistre = true
            return true
        } catch { erreurSauvegarde = error.localizedDescription; return false }
    }
}
