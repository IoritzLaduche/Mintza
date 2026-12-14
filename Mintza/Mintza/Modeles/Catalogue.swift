import Foundation

// Ce contrat reprend les noms renvoyés par l’API PHP.
struct LeconDistante: Decodable, Identifiable, Sendable {
    let idLecon: Int
    let titreLecon: String
    let niveauLecon: String
    let descriptionLecon: String?
    let ordreLecon: Int
    var versionContenu: Int?
    var id: Int { idLecon }
}

enum TypeExercice: String, Decodable, Sendable {
    case qcm, vrai_faux, phrase_trou, dialogue, association, ordre_mots, comprehension_ecrite
}

struct ElementExercice: Decodable, Identifiable, Sendable {
    let id: String
    let texte: String
}

struct PaireExercice: Decodable, Sendable {
    let gaucheId: String
    let droiteId: String
}

struct ContenuExercice: Decodable, Sendable {
    let choix: [ElementExercice]?
    let affirmation: String?
    let phrase: String?
    let situation: String?
    let replique: String?
    let gauche: [ElementExercice]?
    let droite: [ElementExercice]?
    let mots: [ElementExercice]?
    let texte: String?
}

struct CorrectionExercice: Decodable, Sendable {
    let choixId: String?
    let valeur: Bool?
    let paires: [PaireExercice]?
    let ordre: [String]?
}

struct ExerciceDistant: Decodable, Identifiable, Sendable {
    let idExo: Int
    let idLecon: Int
    let typeExo: TypeExercice
    let libelleExo: String
    let contenuExo: ContenuExercice
    let reponseExo: CorrectionExercice
    let explicationExo: String?
    let ordreExo: Int
    var id: Int { idExo }

    // Une réponse incomplète de l’API ne doit pas devenir un exercice impossible.
    func valider() throws {
        func uniques(_ elements: [ElementExercice]) -> Bool {
            Set(elements.map(\.id)).count == elements.count
                && elements.allSatisfy { !$0.id.isEmpty && !$0.texte.isEmpty }
        }
        let valide: Bool
        switch typeExo {
        case .qcm, .phrase_trou, .dialogue, .comprehension_ecrite:
            let choix = contenuExo.choix ?? []
            let base = choix.count == 3 && uniques(choix)
                && choix.contains { $0.id == reponseExo.choixId }
            switch typeExo {
            case .phrase_trou:
                valide = base && (contenuExo.phrase?.components(separatedBy: "___").count == 2)
            case .dialogue:
                valide = base && contenuExo.situation?.isEmpty == false && contenuExo.replique?.isEmpty == false
            case .comprehension_ecrite:
                valide = base && contenuExo.texte?.isEmpty == false
            default: valide = base
            }
        case .vrai_faux:
            valide = contenuExo.affirmation?.isEmpty == false && reponseExo.valeur != nil
        case .association:
            let gauche = contenuExo.gauche ?? [], droite = contenuExo.droite ?? []
            let paires = reponseExo.paires ?? []
            valide = gauche.count == 3 && droite.count == 3 && paires.count == 3
                && uniques(gauche) && uniques(droite)
                && Set(paires.map(\.gaucheId)) == Set(gauche.map(\.id))
                && Set(paires.map(\.droiteId)) == Set(droite.map(\.id))
        case .ordre_mots:
            let mots = contenuExo.mots ?? [], ordre = reponseExo.ordre ?? []
            valide = (3...8).contains(mots.count) && uniques(mots)
                && ordre.count == mots.count && Set(ordre) == Set(mots.map(\.id))
        }
        guard valide, idExo > 0, idLecon > 0, !libelleExo.isEmpty else {
            throw ErreurCatalogue(message: "Le contenu de l’exercice \(idExo) est incomplet. Signalez-le à l’équipe Mintza.")
        }
    }

    func estCorrect(choix: String?, valeur: Bool?, paires: [String: String], ordre: [String]) -> Bool {
        switch typeExo {
        case .qcm, .phrase_trou, .dialogue, .comprehension_ecrite:
            return choix != nil && choix == reponseExo.choixId
        case .vrai_faux:
            return valeur != nil && valeur == reponseExo.valeur
        case .association:
            let attendues = reponseExo.paires ?? []
            return paires.count == attendues.count && !attendues.isEmpty
                && attendues.allSatisfy { paires[$0.gaucheId] == $0.droiteId }
        case .ordre_mots:
            return !ordre.isEmpty && ordre == reponseExo.ordre
        }
    }

    var correctionLisible: String {
        switch typeExo {
        case .qcm, .phrase_trou, .dialogue, .comprehension_ecrite:
            return contenuExo.choix?.first { $0.id == reponseExo.choixId }?.texte ?? ""
        case .vrai_faux: return reponseExo.valeur == true ? "Vrai" : "Faux"
        case .association:
            return (contenuExo.gauche ?? []).map { element in
                let cible = reponseExo.paires?.first { $0.gaucheId == element.id }?.droiteId
                let texte = contenuExo.droite?.first { $0.id == cible }?.texte ?? ""
                return "\(element.texte) → \(texte)"
            }.joined(separator: "\n")
        case .ordre_mots:
            return (reponseExo.ordre ?? []).compactMap { identifiant in
                contenuExo.mots?.first { $0.id == identifiant }?.texte
            }.joined(separator: " ")
        }
    }
}

struct ResultatLeconDistante: Codable, Sendable {
    let bonnesReponses: Int
    let total: Int
}

struct ErreurCatalogue: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

