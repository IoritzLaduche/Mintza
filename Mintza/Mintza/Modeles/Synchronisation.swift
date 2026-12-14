import Foundation

struct OperationSynchronisation: Codable, Identifiable, Sendable {
    var id = UUID()
    var type: String
    var baseRevision = 0
    var jour: String?
    var leconID: Int?
    var leconLocale: String?
    var versionContenu: Int?
    var total: Int?
    var score: Int?
    var prenom: String?
    var nom: String?
    var objectif: Int?
    var positionnement: ResultatPositionnement?
}
struct RefusSynchronisation: Codable, Sendable {
    let id: UUID
    let message: String
    let statut: Int
}
struct ProgressionServeur: Decodable, Sendable {
    let scores: [String: Int]
    let resultatsDistants: [String: ResultatLeconDistante]
    let activites: [String: Int]
    let scoresOraux: [String: Int]
    let positionnement: ResultatPositionnement?
}
struct EtatCompteServeur: Decodable, Sendable {
    let revision: Int
    let profil: ProfilServeurMintza
    let progression: ProgressionServeur
    let acceptees: [UUID]
    let refusees: [RefusSynchronisation]
}

/// Fusion d’un accusé serveur avec les opérations créées pendant la requête.
/// L’identité du compte est vérifiée par le coordinateur avant d’appeler ces règles.
final class FusionSynchronisation {
    static func appliquer(_ distant: EtatCompteServeur, au profil: inout ProfilMintza) {
        let acceptees = Set(distant.acceptees)
        let typesAcquittes = Set((profil.operationsEnAttente ?? []).filter { acceptees.contains($0.id) }.map(\.type))
        profil.operationsEnAttente = (profil.operationsEnAttente ?? []).filter { !acceptees.contains($0.id) }
        let restants = Set(profil.operationsEnAttente?.map(\.id) ?? [])
        let nouvelles = Set(distant.refusees.map(\.id))
        profil.refusSynchronisation = distant.refusees + (profil.refusSynchronisation ?? []).filter { restants.contains($0.id) && !nouvelles.contains($0.id) }
        profil.revisionServeur = distant.revision
        profil.prenom = distant.profil.prenom ?? profil.prenom
        profil.nom = distant.profil.nom ?? profil.nom
        profil.objectif = distant.profil.objectif ?? profil.objectif
        profil.aMotDePasse = distant.profil.aMotDePasse
        profil.googleLie = distant.profil.googleLie
        profil.scores = distant.progression.scores
        profil.resultatsDistants = distant.progression.resultatsDistants
        profil.activites = distant.progression.activites
        profil.scoresOraux = distant.progression.scoresOraux
        profil.positionnement = distant.progression.positionnement
        profil.positionnementRequis = distant.progression.positionnement == nil
        let refusees = Set(profil.refusSynchronisation?.map(\.id) ?? [])
        profil.operationsEnAttente = profil.operationsEnAttente?.map { op in
            var op = op
            if ["profil", "positionnement"].contains(op.type), typesAcquittes.contains(op.type), !refusees.contains(op.id) {
                op.baseRevision = distant.revision
            }
            return op
        }
        for o in profil.operationsEnAttente ?? [] where !refusees.contains(o.id) { rejouer(o, sur: &profil) }
    }
    static func rejouer(_ o: OperationSynchronisation, sur p: inout ProfilMintza) {
        switch o.type {
        case "profil":
            if let v = o.prenom { p.prenom = v }; if let v = o.nom { p.nom = v }; if let v = o.objectif { p.objectif = v }
        case "positionnement":
            p.positionnement = o.positionnement; p.positionnementRequis = false; p.positionnementEnCours = nil
        case "locale":
            if let cle = o.leconLocale, let score = o.score { p.scores[cle] = max(p.scores[cle] ?? 0, score) }
            if let jour = o.jour { p.activites[jour, default: 0] += 1 }
        case "lecon":
            if let cle = o.leconID.map(String.init), let score = o.score, let total = o.total {
                var resultats = p.resultatsDistants ?? [:]
                if resultats[cle]?.total != total || score > (resultats[cle]?.bonnesReponses ?? -1) {
                    resultats[cle] = ResultatLeconDistante(bonnesReponses: score, total: total)
                }
                p.resultatsDistants = resultats
            }
            if let jour = o.jour { p.activites[jour, default: 0] += 1 }
        default: break
        }
    }
}
