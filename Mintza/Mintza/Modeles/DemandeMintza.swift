import Foundation

enum StatutDemande: String, Codable {
    case attente = "En attente", validee = "Validée", refusee = "Refusée"
}

struct DemandeMintza: Codable, Identifiable {
    var id = UUID()
    var commerce: CommerceMintza
    var auteur: UUID
    var miseAJour: Bool
    var date = Date()
    var statut: StatutDemande = .attente
    var motif = ""
}
