import Foundation

struct ExerciceRepetitionOrale: Decodable, Identifiable, Sendable {
    let idExo: Int
    let idLecon: Int
    let cleContenu: String
    let niveau: String
    let phrase: String
    let traduction: String
    let consigneFR: String
    let consigneEU: String
    let audioURL: String
    let dureeMaxSecondes: Int
    var id: Int { idExo }

    func adresseAudio(depuis api: URL) throws -> URL {
        guard idExo > 0, idLecon > 0, ["A1", "A2", "B1"].contains(niveau),
              !phrase.isEmpty, !consigneFR.isEmpty, !consigneEU.isEmpty,
              cleContenu.hasPrefix("mintza-oral-"), cleContenu.count <= 100,
              cleContenu.allSatisfy({ "abcdefghijklmnopqrstuvwxyz0123456789-".contains($0) }),
              (1...15).contains(dureeMaxSecondes),
              audioURL == "audio/references/\(cleContenu).mp3",
              let url = URL(string: audioURL, relativeTo: api)?.absoluteURL,
              url.scheme == "https", url.host == api.host, url.port == api.port,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else {
            throw ErreurMintza("Le contenu de cet exercice oral est indisponible.")
        }
        return url
    }
}

struct ResultatRepetitionOrale: Decodable, Sendable, Equatable {
    let transcription: String
    let reconnue: Bool
    let dureeTraitement: Double
    let evaluation: EvaluationRepetitionOrale?

    init(transcription: String, reconnue: Bool, dureeTraitement: Double, evaluation: EvaluationRepetitionOrale? = nil) {
        self.transcription = transcription; self.reconnue = reconnue
        self.dureeTraitement = dureeTraitement; self.evaluation = evaluation
    }
}

struct EvaluationRepetitionOrale: Decodable, Sendable, Equatable {
    let pourcentage: Int
    let substitutions: Int
    let omissions: Int
    let ajouts: Int
    let motsAttendus: Int

    private enum CodingKeys: String, CodingKey { case pourcentage, substitutions, omissions, ajouts, motsAttendus }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pourcentage = try c.decode(Int.self, forKey: .pourcentage)
        substitutions = try c.decode(Int.self, forKey: .substitutions)
        omissions = try c.decode(Int.self, forKey: .omissions)
        ajouts = try c.decode(Int.self, forKey: .ajouts)
        motsAttendus = try c.decode(Int.self, forKey: .motsAttendus)
        guard (0...100).contains(pourcentage), substitutions >= 0, omissions >= 0, ajouts >= 0, motsAttendus > 0 else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Évaluation orale invalide"))
        }
    }
}

enum PhaseRepetitionOrale: Equatable {
    case chargement, prete, ecoute, autorisation, enregistrement, reecoute, envoi, resultat, terminee
}
