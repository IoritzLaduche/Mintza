import Foundation

@MainActor
protocol RepetitionOraleService {
    var adresseAPI: URL { get }
    func exercices(idLecon: Int) async throws -> [ExerciceRepetitionOrale]
    func transcrire(_ audio: Data, exercice: ExerciceRepetitionOrale) async throws -> ResultatRepetitionOrale
}

@MainActor
protocol AudioRepetitionService: AnyObject {
    var interruption: (() -> Void)? { get set }
    func demanderAutorisation() async -> Bool
    func lireReference(_ url: URL) async throws
    func lireEnregistrement(_ audio: Data) async throws
    func commencer(dureeMax: Int) throws
    func arreter() throws -> Data
    func annuler()
}

/// Message localisable et code de diagnostic sans chemin de fichier ni donnée audio.
struct ErreurDemarrageMicrophone: LocalizedError {
    let message: String
    let diagnostic: String
    var errorDescription: String? { message }
}
