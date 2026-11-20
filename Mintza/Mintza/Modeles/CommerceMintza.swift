import Foundation

enum CategorieCommerce: String, Codable, CaseIterable, Identifiable {
    case cafe = "Café", restaurant = "Restaurant", boutique = "Boutique", culture = "Culture"
    var id: String { rawValue }
    var icone: String {
        switch self {
        case .cafe: "cup.and.saucer.fill"
        case .restaurant: "fork.knife"
        case .boutique: "basket.fill"
        case .culture: "books.vertical.fill"
        }
    }
}

struct CommerceMintza: Codable, Identifiable {
    var id = UUID()
    var proprietaire: UUID?
    var nom = ""
    var categorie: CategorieCommerce = .cafe
    var adresse = ""
    var ville = "Bayonne"
    var latitude = 43.4929
    var longitude = -1.4748
    var telephone = ""
    var horaires = ""
    var pratique = ""
    var demonstration = false

    static let exemples: [CommerceMintza] = [
        CommerceMintza(nom: "Kafe Mintza", categorie: .cafe, adresse: "Centre-ville (repère fictif)", ville: "Bayonne", latitude: 43.4905, longitude: -1.4750, horaires: "Lun–sam · 9 h–18 h", pratique: "Commandez un café et échangez quelques mots en euskara.", demonstration: true),
        CommerceMintza(nom: "Itsasoa", categorie: .restaurant, adresse: "Quartier des Halles (repère fictif)", ville: "Biarritz", latitude: 43.4804, longitude: -1.5612, horaires: "Mar–sam · 12 h–14 h / 19 h–22 h", pratique: "Entraînez-vous à saluer et à commander votre repas.", demonstration: true),
        CommerceMintza(nom: "Bertako Denda", categorie: .boutique, adresse: "Centre-ville (repère fictif)", ville: "Anglet", latitude: 43.4821, longitude: -1.5183, horaires: "Lun–sam · 10 h–19 h", pratique: "Posez une question simple sur les produits.", demonstration: true),
        CommerceMintza(nom: "Liburu Txokoa", categorie: .culture, adresse: "Petit Bayonne (repère fictif)", ville: "Bayonne", latitude: 43.4894, longitude: -1.4722, horaires: "Mar–sam · 10 h–18 h", pratique: "Découvrez des livres et présentez-vous en basque.", demonstration: true)
    ]
}
