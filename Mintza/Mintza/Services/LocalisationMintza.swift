import Foundation
import CoreLocation
import Combine

@MainActor
final class LocalisationMintza: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var position: CLLocation?
    @Published var erreur: String?
    @Published var recherche = false
    private let gestionnaire = CLLocationManager()
    override init() {
        super.init()
        gestionnaire.delegate = self
        gestionnaire.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }
    func demander() {
        recherche = true
        switch gestionnaire.authorizationStatus {
        case .notDetermined: gestionnaire.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse: gestionnaire.requestLocation()
        case .denied, .restricted:
            recherche = false
            erreur = "La localisation est désactivée. Vous pouvez toujours explorer la carte, ou autoriser Mintza dans les réglages iOS."
        @unknown default: recherche = false
        }
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard recherche else { return }
        if manager.authorizationStatus != .notDetermined { demander() }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        position = locations.last
        recherche = false
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        recherche = false
        erreur = "Votre position est indisponible pour le moment. La carte du BAB reste accessible."
    }
}

