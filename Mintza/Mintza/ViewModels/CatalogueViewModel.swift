import Foundation
import Combine

@MainActor
final class CatalogueViewModel: ObservableObject {
    @Published private(set) var lecons: [LeconDistante] = []
    @Published private(set) var chargement = false
    @Published private(set) var erreur: String?
    private var dejaCharge = false
    let service: any CatalogueService

    init(service: (any CatalogueService)? = nil) { self.service = service ?? ServiceCatalogue() }

    func charger(force: Bool = false) async {
        guard !chargement, force || !dejaCharge else { return }
        chargement = true
        erreur = nil
        defer { chargement = false }
        do {
            lecons = try await service.lecons()
            dejaCharge = true
        } catch is CancellationError { }
        catch { self.erreur = error.localizedDescription }
    }
}
