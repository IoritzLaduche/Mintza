import Foundation
import Combine
import MapKit
import CoreLocation

@MainActor
final class FicheCommerceViewModel: ObservableObject {
    @Published var erreur: String?
    func commerce(id: UUID, etat: EtatMintza) -> CommerceMintza? { etat.commerces.first { $0.id == id } }
    func basculerFavori(_ commerce: CommerceMintza, magasin: SessionViewModel) {
        do { try magasin.basculerFavori(commerce) } catch { erreur = error.localizedDescription }
    }
    func ouvrirItineraire(_ commerce: CommerceMintza) {
        let lieu = MKMapItem(location: CLLocation(latitude: commerce.latitude, longitude: commerce.longitude), address: nil)
        lieu.name = commerce.nom
        lieu.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }

}
