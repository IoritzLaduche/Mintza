import Foundation
import Combine

@MainActor
final class LeconViewModel: ObservableObject {
    @Published var exercices: [ExerciceDistant] = []
    @Published var chargement = true
    @Published var erreur: String?

    func charger(idLecon: Int, service: any CatalogueService) async {
        chargement = true
        erreur = nil
        defer { chargement = false }
        do { exercices = try await service.exercices(idLecon: idLecon) }
        catch is CancellationError { }
        catch { self.erreur = error.localizedDescription }
    }
}
