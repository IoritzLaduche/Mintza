import Foundation

struct EtatMintza: Codable {
    var profils: [ProfilMintza] = []
    var session: UUID?
    var commerces = CommerceMintza.exemples
    var demandes: [DemandeMintza] = []
}
