import Foundation

enum CompetencePositionnement: String, Codable, CaseIterable {
    case information, formes, liens, interpretation

    var titre: String {
        switch self {
        case .information: "Comprendre les informations"
        case .formes: "Comprendre les formes en contexte"
        case .liens: "Suivre les liens du texte"
        case .interpretation: "Interpréter l’intention et le registre"
        }
    }
}

struct QuestionPositionnement: Codable, Identifiable {
    let id: String
    let niveau: String
    let competence: CompetencePositionnement
    let difficulte: Int
    let objectif: String
    let texte: String
    let enonce: String
    let enonceFrancais: String
    let choix: [ChoixPositionnement]
    let reponseID: String
    let explication: String
    let explicationBasque: String
    let reference: String
    let validationPedagogique: String
}

struct ChoixPositionnement: Codable, Identifiable {
    let id: String
    let texte: String
}

struct TestPositionnement: Codable {
    let version: String
    let questions: [QuestionPositionnement]

    static func charger(bundle: Bundle = .main) throws -> TestPositionnement {
        guard let url = bundle.url(forResource: "positionnement", withExtension: "json") else {
            throw ErreurMintza("Le test de positionnement est indisponible.")
        }
        let test = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        try test.valider()
        return test
    }

    func valider() throws {
        let niveaux = EvaluationPositionnement.niveaux
        let competences = CompetencePositionnement.allCases
        guard !version.isEmpty, questions.count >= 72,
              Set(questions.map(\.id)).count == questions.count,
              niveaux.allSatisfy({ niveau in
                  competences.allSatisfy { competence in
                      let groupe = questions.filter { $0.niveau == niveau && $0.competence == competence }
                      return groupe.filter { $0.difficulte == 1 }.count >= 2
                        && groupe.filter { $0.difficulte == 2 }.count >= 1
                  }
              }),
              questions.allSatisfy({ question in
                  !question.id.isEmpty && !question.texte.isEmpty && !question.enonce.isEmpty
                    && !question.enonceFrancais.isEmpty && !question.objectif.isEmpty
                    && !question.explication.isEmpty && !question.explicationBasque.isEmpty
                    && !question.reference.isEmpty && ["a_relire", "relue"].contains(question.validationPedagogique)
                    && niveaux.contains(question.niveau) && (1...2).contains(question.difficulte)
                    && question.choix.count == 4 && Set(question.choix.map(\.id)).count == 4
                    && Set(question.choix.map(\.texte)).count == 4
                    && question.choix.allSatisfy { !$0.id.isEmpty && !$0.texte.isEmpty }
                    && question.choix.contains { $0.id == question.reponseID }
              }) else { throw ErreurMintza("Le test de positionnement est indisponible.") }
    }
}

struct ReponsePositionnement: Codable {
    let questionID: String
    let choixID: String?
}

struct ResultatPositionnement: Codable, Sendable {
    let versionTest: String
    let date: Date
    let niveauRecommande: String
    let scores: [String: Int]
    let totalQuestions: Int
    let debutant: Bool
    // Champs optionnels : les résultats du test fixe de 2026-11-19 restent lisibles.
    var niveauMaitrise: String? = nil
    var questionsParNiveau: [String: Int]? = nil
    var profilHeterogene: Bool? = nil

    func nombreQuestions(pour niveau: String) -> Int? {
        if let questionsParNiveau { return questionsParNiveau[niveau] }
        return scores[niveau] == nil ? nil : 4
    }
}

struct BrouillonPositionnement: Codable {
    let versionTest: String
    let graine: UInt64
    let reponses: [ReponsePositionnement]
    let date: Date
}
