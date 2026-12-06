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

struct ResultatRepetitionOrale: Decodable, Sendable {
    let transcription: String
    let reconnue: Bool
    let dureeTraitement: Double
}

enum PhaseRepetitionOrale: Equatable {
    case chargement, prete, ecoute, autorisation, enregistrement, reecoute, envoi, resultat, terminee
}
