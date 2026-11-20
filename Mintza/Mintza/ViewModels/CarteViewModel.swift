import Foundation
import Combine
import CoreLocation

@MainActor
final class CarteViewModel: ObservableObject {
    @Published var recherche = ""
    @Published var categorie: CategorieCommerce?
    @Published var favorisSeulement = false

    private let localisation: LocalisationMintza
    private var observationLocalisation: AnyCancellable?

    init(localisation: LocalisationMintza? = nil) {
        self.localisation = localisation ?? LocalisationMintza()
        observationLocalisation = self.localisation.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }
    var position: CLLocation? { localisation.position }
    var recherchePosition: Bool { localisation.recherche }
    var erreurLocalisation: String? {
        get { localisation.erreur }
        set { localisation.erreur = newValue }
    }
    func demanderPosition() { localisation.demander() }

    func resultats(commerces: [CommerceMintza], favoris: Set<UUID>) -> [CommerceMintza] {
        commerces.filter { commerce in
            (categorie == nil || commerce.categorie == categorie) &&
            (!favorisSeulement || favoris.contains(commerce.id)) &&
            (recherche.isEmpty || "\(commerce.nom) \(commerce.ville) \(commerce.adresse)".localizedStandardContains(recherche))
        }.sorted { $0.nom.localizedStandardCompare($1.nom) == .orderedAscending }
    }
}
