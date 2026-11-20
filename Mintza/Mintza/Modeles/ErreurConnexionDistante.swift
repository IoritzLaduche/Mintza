import Foundation

struct ErreurConnexionDistante: LocalizedError {
    let message: String
    var statut: Int? = nil
    var errorDescription: String? { message }
}
