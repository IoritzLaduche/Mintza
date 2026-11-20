import Foundation

protocol DepotEtatMintza {
    func charger() throws -> EtatMintza
    func enregistrer(_ etat: EtatMintza) throws
}

/// Conserve le nom du fichier et le format JSON utilisés avant la migration MVVM.
struct DepotEtatJSON: DepotEtatMintza {
    let fichier: URL
    func charger() throws -> EtatMintza {
        guard FileManager.default.fileExists(atPath: fichier.path) else { return EtatMintza() }
        return try JSONDecoder().decode(EtatMintza.self, from: Data(contentsOf: fichier))
    }
    func enregistrer(_ etat: EtatMintza) throws {
        let donnees = try JSONEncoder().encode(etat)
        try FileManager.default.createDirectory(at: fichier.deletingLastPathComponent(), withIntermediateDirectories: true)
        try donnees.write(to: fichier, options: .atomic)
    }
}
