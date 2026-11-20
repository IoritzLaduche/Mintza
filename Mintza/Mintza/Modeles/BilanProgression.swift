import Foundation

struct BilanProgression {
    let profil: ProfilMintza?
    var nombreLeconsTerminees: Int { (profil?.scores.count ?? 0) + (profil?.resultatsDistants?.count ?? 0) }
    var sansFaute: Bool {
        profil?.scores.values.contains(5) == true || profil?.resultatsDistants?.values.contains { $0.total > 0 && $0.bonnesReponses == $0.total } == true
    }
    var xp: Int {
        let anciens = profil?.scores.values.reduce(0, +) ?? 0
        let distants = profil?.resultatsDistants?.values.reduce(0) { $0 + $1.bonnesReponses } ?? 0
        return (anciens + distants) * 10
    }
}
