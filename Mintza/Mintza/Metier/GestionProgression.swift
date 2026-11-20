import Foundation

/// Règles de progression et modifications du profil, indépendantes de SwiftUI et du stockage.
final class GestionProgression {
    static func modifierProfil(prenom: String, nom: String, objectif: Int, etat: inout EtatMintza) throws {
        guard let index = etat.profils.firstIndex(where: { $0.id == etat.session }) else { throw ErreurMintza("Connectez-vous pour modifier votre profil.") }
        let prenom = prenom.trimmingCharacters(in: .whitespacesAndNewlines)
        let nom = nom.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prenom.isEmpty, !nom.isEmpty, (1...5).contains(objectif) else { throw ErreurMintza("Renseignez votre nom et votre prénom.") }
        etat.profils[index].prenom = prenom
        etat.profils[index].nom = nom
        etat.profils[index].objectif = objectif
    }

    static func terminer(_ lecon: LeconMintza, score: Int, etat: inout EtatMintza) throws {
        guard let index = etat.profils.firstIndex(where: { $0.id == etat.session }) else { return }
        guard (0...lecon.questions.count).contains(score) else { throw ErreurMintza("Score invalide.") }
        etat.profils[index].scores[lecon.id] = max(etat.profils[index].scores[lecon.id] ?? 0, score)
        etat.profils[index].activites[CalendrierActivite.cleJour(), default: 0] += 1
    }

    static func terminer(_ lecon: LeconDistante, score: Int, total: Int, etat: inout EtatMintza) throws {
        guard total > 0, (0...total).contains(score) else { throw ErreurMintza("Score invalide.") }
        guard let index = etat.profils.firstIndex(where: { $0.id == etat.session }) else { return }
        var resultats = etat.profils[index].resultatsDistants ?? [:]
        let cle = String(lecon.id)
        let nouveau = ResultatLeconDistante(bonnesReponses: score, total: total)
        if let ancien = resultats[cle], ancien.total == total {
            if score > ancien.bonnesReponses { resultats[cle] = nouveau }
        } else { resultats[cle] = nouveau }
        etat.profils[index].resultatsDistants = resultats
        etat.profils[index].activites[CalendrierActivite.cleJour(), default: 0] += 1
    }

    static func basculerFavori(_ commerce: CommerceMintza, etat: inout EtatMintza) throws {
        guard let index = etat.profils.firstIndex(where: { $0.id == etat.session }) else { throw ErreurMintza("Connectez-vous pour enregistrer vos favoris.") }
        if etat.profils[index].favoris.contains(commerce.id) { etat.profils[index].favoris.remove(commerce.id) }
        else { etat.profils[index].favoris.insert(commerce.id) }
    }

    static func enregistrerPositionnement(_ resultat: ResultatPositionnement, pour profilID: UUID, etat: inout EtatMintza) throws {
        guard etat.session == profilID,
              let index = etat.profils.firstIndex(where: { $0.id == profilID && !$0.demonstration }) else {
            throw ErreurMintza("Connectez-vous au compte concerné pour enregistrer le positionnement.")
        }
        guard EvaluationPositionnement.niveaux.contains(resultat.niveauRecommande) else {
            throw ErreurMintza("Réponse de positionnement invalide.")
        }
        etat.profils[index].positionnement = resultat
        etat.profils[index].positionnementRequis = false
        etat.profils[index].positionnementEnCours = nil
    }

    static func sauvegarderPositionnement(_ brouillon: BrouillonPositionnement, pour profilID: UUID, etat: inout EtatMintza) throws {
        guard etat.session == profilID,
              let index = etat.profils.firstIndex(where: { $0.id == profilID && !$0.demonstration }) else {
            throw ErreurMintza("Connectez-vous au compte concerné pour enregistrer le positionnement.")
        }
        guard !brouillon.versionTest.isEmpty, brouillon.reponses.count <= EvaluationPositionnement.maximumQuestions,
              Set(brouillon.reponses.map(\.questionID)).count == brouillon.reponses.count else {
            throw ErreurMintza("Réponse de positionnement invalide.")
        }
        etat.profils[index].positionnementEnCours = brouillon
    }

    static func effacerBrouillonPositionnement(pour profilID: UUID, etat: inout EtatMintza) throws {
        guard etat.session == profilID,
              let index = etat.profils.firstIndex(where: { $0.id == profilID && !$0.demonstration }) else {
            throw ErreurMintza("Connectez-vous au compte concerné pour enregistrer le positionnement.")
        }
        etat.profils[index].positionnementEnCours = nil
    }
}
