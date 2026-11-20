import Foundation

/// Autorisations et cycle de validation des commerces du prototype local.
final class GestionCommerces {
    static func verifierCommerce(_ commerce: CommerceMintza) throws {
        let textes = [commerce.nom, commerce.adresse, commerce.ville, commerce.horaires, commerce.pratique]
        guard textes.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { throw ErreurMintza("Complétez le nom, l’adresse, la ville, les horaires et les informations de pratique.") }
        guard commerce.latitude.isFinite, commerce.longitude.isFinite,
              (43.30...43.65).contains(commerce.latitude), (-1.75 ... -1.25).contains(commerce.longitude) else {
            throw ErreurMintza("Placez le commerce dans le secteur Bayonne–Anglet–Biarritz (latitude 43,30 à 43,65 ; longitude −1,75 à −1,25).")
        }
    }

    static func soumettre(_ commerce: CommerceMintza, miseAJour: Bool, etat: inout EtatMintza) throws {
        let profil = etat.profils.first { $0.id == etat.session }
        let estAdmin = profil?.role == .administrateur

        guard let profil, profil.role == .commercant || estAdmin else { throw ErreurMintza("Un profil commerçant est nécessaire.") }
        try Self.verifierCommerce(commerce)
        guard !etat.demandes.contains(where: { $0.commerce.id == commerce.id && $0.statut == .attente }) else { throw ErreurMintza("Une demande est déjà en attente pour cette fiche.") }
        if !miseAJour && etat.commerces.contains(where: { $0.id == commerce.id }) {
            throw ErreurMintza("Ce commerce est déjà publié. Utilisez la modification de fiche.")
        }
        if miseAJour {
            guard let original = etat.commerces.first(where: { $0.id == commerce.id }), original.proprietaire == profil.id || estAdmin else { throw ErreurMintza("Cette fiche ne peut pas être modifiée par votre compte.") }
        }
        var fiche = commerce
        if !miseAJour { fiche.proprietaire = profil.id; fiche.demonstration = profil.demonstration }
        etat.demandes.append(DemandeMintza(commerce: fiche, auteur: profil.id, miseAJour: miseAJour))
    }

    static func moderer(_ id: UUID, accepter: Bool, motif: String, etat: inout EtatMintza) throws {
        let profil = etat.profils.first { $0.id == etat.session }
        let estAdmin = profil?.role == .administrateur

        guard estAdmin else { throw ErreurMintza("Accès réservé à l’administration de démonstration.") }
        guard let index = etat.demandes.firstIndex(where: { $0.id == id && $0.statut == .attente }) else { throw ErreurMintza("Cette demande a déjà été traitée.") }
        let motif = motif.trimmingCharacters(in: .whitespacesAndNewlines)
        guard accepter || !motif.isEmpty else { throw ErreurMintza("Indiquez un motif de refus pour le commerçant.") }
        let demande = etat.demandes[index]
        if accepter {
            try Self.verifierCommerce(demande.commerce)
            if demande.miseAJour {
                guard let fiche = etat.commerces.firstIndex(where: { $0.id == demande.commerce.id }) else { throw ErreurMintza("La fiche a été retirée. Refusez cette demande devenue obsolète.") }
                etat.commerces[fiche] = demande.commerce
            } else { etat.commerces.append(demande.commerce) }
        }
        etat.demandes[index].statut = accepter ? .validee : .refusee
        etat.demandes[index].motif = motif
    }

    static func modifierCommerce(_ commerce: CommerceMintza, etat: inout EtatMintza) throws {
        let profil = etat.profils.first { $0.id == etat.session }
        let estAdmin = profil?.role == .administrateur

        guard estAdmin, let index = etat.commerces.firstIndex(where: { $0.id == commerce.id }) else { throw ErreurMintza("Fiche introuvable ou accès non autorisé.") }
        guard !etat.demandes.contains(where: { $0.commerce.id == commerce.id && $0.statut == .attente }) else { throw ErreurMintza("Traitez la demande en attente avant de modifier cette fiche.") }
        try Self.verifierCommerce(commerce)
        etat.commerces[index] = commerce
    }

    static func retirerCommerce(_ id: UUID, etat: inout EtatMintza) throws {
        let profil = etat.profils.first { $0.id == etat.session }
        let estAdmin = profil?.role == .administrateur

        guard estAdmin else { throw ErreurMintza("Accès réservé à l’administration.") }
        etat.commerces.removeAll { $0.id == id }
        for index in etat.profils.indices { etat.profils[index].favoris.remove(id) }
        for index in etat.demandes.indices where etat.demandes[index].commerce.id == id && etat.demandes[index].statut == .attente {
            etat.demandes[index].statut = .refusee
            etat.demandes[index].motif = "La fiche a été retirée de la carte par l’administration."
        }
    }
}
