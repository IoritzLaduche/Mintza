import Foundation

enum EtapePositionnement {
    case questions(niveau: String, confirmation: Bool)
    case termine(ResultatPositionnement)
}

/// Règles d’orientation explicites, sans prétention de calibration psychométrique.
final class EvaluationPositionnement {
    static let niveaux = ["A1", "A2", "B1", "B2", "C1", "C2"]
    static let maximumQuestions = 48

    static func etape(test: TestPositionnement, reponses: [ReponsePositionnement], date: Date = Date()) throws -> EtapePositionnement {
        try test.valider()
        let banque = Dictionary(uniqueKeysWithValues: test.questions.map { ($0.id, $0) })
        guard Set(reponses.map(\.questionID)).count == reponses.count,
              reponses.allSatisfy({ reponse in
                  guard let question = banque[reponse.questionID] else { return false }
                  return reponse.choixID == nil || question.choix.contains { $0.id == reponse.choixID }
              }) else { throw ErreurMintza("Réponse de positionnement invalide.") }
        var position = 0
        var scores: [String: Int] = [:]
        var nombres: [String: Int] = [:]
        var dernierPalier: String?
        var heterogene = false

        func terminer(_ niveau: String) throws -> EtapePositionnement {
            guard position == reponses.count else { throw ErreurMintza("Réponse de positionnement invalide.") }
            return .termine(ResultatPositionnement(versionTest: test.version, date: date, niveauRecommande: niveau,
                scores: scores, totalQuestions: reponses.count, debutant: false, niveauMaitrise: dernierPalier,
                questionsParNiveau: nombres, profilHeterogene: heterogene))
        }

        for (rang, niveau) in niveaux.enumerated() {
            let restantes = Array(reponses.dropFirst(position))
            let bloc = Array(restantes.prefix { banque[$0.questionID]?.niveau == niveau })
            guard bloc.count <= 8, bloc.count == restantes.count || bloc.count >= 4 else {
                throw ErreurMintza("Réponse de positionnement invalide.")
            }
            // Chaque groupe de quatre couvre les quatre compétences, avec un support indépendant.
            for (debut, groupe) in [(0, Array(bloc.prefix(4))), (4, Array(bloc.dropFirst(4)))] where !groupe.isEmpty {
                let attendue = debut == 0 ? 1 : 2
                guard Set(groupe.compactMap { banque[$0.questionID]?.competence }).count == groupe.count,
                      groupe.allSatisfy({ banque[$0.questionID]?.difficulte == attendue }) else {
                    throw ErreurMintza("Réponse de positionnement invalide.")
                }
            }
            guard bloc.count >= 4 else {
                guard bloc.count == restantes.count else { throw ErreurMintza("Réponse de positionnement invalide.") }
                return .questions(niveau: niveau, confirmation: false)
            }
            let initial = bloc.prefix(4).filter { banque[$0.questionID]?.reponseID == $0.choixID }.count
            let besoinConfirmation = initial > 1 && (initial < 4 || rang >= 3)
            if besoinConfirmation && bloc.count < 8 {
                guard bloc.count == restantes.count else { throw ErreurMintza("Réponse de positionnement invalide.") }
                return .questions(niveau: niveau, confirmation: true)
            }
            guard besoinConfirmation || bloc.count == 4 else { throw ErreurMintza("Réponse de positionnement invalide.") }
            let bonnes = bloc.filter { banque[$0.questionID]?.reponseID == $0.choixID }
            scores[niveau] = bonnes.count
            nombres[niveau] = bloc.count
            position += bloc.count
            let confirmation = bonnes.filter { banque[$0.questionID]?.difficulte == 2 }.count
            if besoinConfirmation && abs(initial - confirmation) >= 3 { heterogene = true }
            let couverture = Set(bonnes.compactMap { banque[$0.questionID]?.competence }).count == 4
            let etaye = besoinConfirmation ? bonnes.count >= 6 && couverture : initial == 4
            guard etaye else { return try terminer(niveau) }
            dernierPalier = niveau
        }
        return try terminer("C2")
    }

    static func evaluer(test: TestPositionnement, reponses: [ReponsePositionnement], date: Date = Date()) throws -> ResultatPositionnement {
        guard case let .termine(resultat) = try etape(test: test, reponses: reponses, date: date) else {
            throw ErreurMintza("Terminez le test avant d’enregistrer votre niveau.")
        }
        return resultat
    }

    static func debuter(date: Date = Date()) -> ResultatPositionnement {
        ResultatPositionnement(versionTest: "debutant-v2", date: date, niveauRecommande: "A1",
            scores: [:], totalQuestions: 0, debutant: true, questionsParNiveau: [:], profilHeterogene: false)
    }
}

/// Tirage renouvelé des supports et des positions de réponse. La graine n’est utilisée que pour reproduire un test.
struct GenerateurPositionnement: RandomNumberGenerator {
    private var etat: UInt64
    init(graine: UInt64) { etat = graine }
    mutating func next() -> UInt64 {
        etat &+= 0x9E3779B97F4A7C15
        var z = etat
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

@MainActor
protocol EnregistrementPositionnement {
    func enregistrerPositionnement(_ resultat: ResultatPositionnement, pour profilID: UUID) throws
}

@MainActor
protocol ConservationPositionnement: EnregistrementPositionnement {
    func sauvegarderPositionnement(_ brouillon: BrouillonPositionnement, pour profilID: UUID) throws
    func effacerBrouillonPositionnement(pour profilID: UUID) throws
}
