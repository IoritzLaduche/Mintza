import SwiftUI
import MapKit

struct VueEspaceCommercant: View {
    @StateObject private var modele = CommercantViewModel()
    @EnvironmentObject private var magasin: SessionViewModel
    var body: some View {
        Group {
            if modele.peutGerer(profil: magasin.profil) {
                List {
                    Section {
                        Text("Faites vivre l’euskara dans votre commerce.").font(.title3.bold())
                        NavigationLink { VueFormulaireCommerce() } label: { Label("Référencer un commerce", systemImage: "plus.circle.fill") }
                    } footer: { Text("Chaque demande est examinée par l’administration avant publication sur la carte.") }
                    Section("Mes commerces publiés") {
                        if magasin.mesCommerces.isEmpty { Text("Aucun commerce publié pour le moment.").foregroundStyle(.secondary) }
                        ForEach(magasin.mesCommerces) { commerce in
                            NavigationLink { VueFormulaireCommerce(commerce: commerce) } label: { LigneCommerce(commerce: commerce) }
                        }
                    }
                    Section("Suivi de mes demandes") {
                        if magasin.mesDemandes.isEmpty { Text("Vos demandes et leurs réponses apparaîtront ici.").foregroundStyle(.secondary) }
                        ForEach(magasin.mesDemandes) { demande in
                            NavigationLink { VueSuiviDemande(demandeID: demande.id) } label: { LigneDemande(demande: demande) }
                        }
                    }
                }
            } else {
                VStack(spacing: 20) {
                    ContentUnavailableView("Rejoindre les Mintzakide", systemImage: "storefront", description: Text("Créez un profil commerçant pour proposer votre lieu et suivre sa validation."))
                    if magasin.profil == nil {
                        NavigationLink("Se connecter ou essayer la démo", destination: VueConnexion())
                    } else {
                        Text("Votre profil actuel est apprenant. Déconnectez-vous dans Profil pour utiliser ou créer un compte commerçant.").multilineTextAlignment(.center)
                    }
                }.padding(24)
            }
        }.fondFormulaireMintza().toolbar(.visible, for: .navigationBar).navigationTitle("Espace commerçant").navigationBarTitleDisplayMode(.inline)
    }
}

struct LigneDemande: View {
    let demande: DemandeMintza
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(demande.commerce.nom).font(.headline)
            Text(LocalizedStringKey(demande.miseAJour ? "Mise à jour de fiche" : "Nouveau référencement")).font(.caption).foregroundStyle(.secondary)
            HStack {
                Label(LocalizedStringKey(demande.statut.rawValue), systemImage: demande.statut == .attente ? "clock" : demande.statut == .validee ? "checkmark.circle" : "xmark.circle")
                    .foregroundStyle(demande.statut == .refusee ? Color.rougeMintza : .vertMintza)
                Spacer()
                Text(demande.date, style: .date).foregroundStyle(.secondary)
            }.font(.caption)
        }.padding(.vertical, 4)
    }
}

struct VueSuiviDemande: View {
    @StateObject private var modele = CommercantViewModel()
    @EnvironmentObject private var magasin: SessionViewModel
    let demandeID: UUID
    var body: some View {
        List {
            if let demande = modele.demande(id: demandeID, etat: magasin.etat, profil: magasin.profil) {
                Section { LigneDemande(demande: demande) }
                Section("Informations transmises") { InformationsCommerce(commerce: demande.commerce) }
                if !demande.motif.isEmpty { Section("Réponse de l’administration") { Text(demande.motif) } }
                if demande.statut == .attente {
                    Section { Text("Votre demande est en attente de validation. Une fiche déjà publiée reste visible avec ses anciennes informations pendant l’examen.") }
                }
                if modele.peutResoumettre(demande, etat: magasin.etat) {
                    Section { NavigationLink("Corriger et soumettre à nouveau") { VueFormulaireCommerce(commerce: demande.commerce, miseAJour: demande.miseAJour) } }
                }
            } else { Text("Demande introuvable.") }
        }.fondFormulaireMintza().toolbar(.visible, for: .navigationBar).navigationTitle("Suivi de demande").navigationBarTitleDisplayMode(.inline)
    }
}

struct InformationsCommerce: View {
    let commerce: CommerceMintza
    var body: some View {
        LabeledContent("Catégorie", value: commerce.categorie.rawValue)
        LabeledContent("Adresse", value: commerce.adresse)
        LabeledContent("Ville", value: commerce.ville)
        LabeledContent("Horaires", value: commerce.horaires)
        if !commerce.telephone.isEmpty { LabeledContent("Téléphone", value: commerce.telephone) }
        Text(commerce.pratique)
        Text("Position : \(commerce.latitude.formatted(.number.precision(.fractionLength(5)))), \(commerce.longitude.formatted(.number.precision(.fractionLength(5))))")
            .font(.caption).foregroundStyle(.secondary)
    }
}

struct VueFormulaireCommerce: View {
    @StateObject private var modele: FormulaireCommerceViewModel
    @EnvironmentObject private var magasin: SessionViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var carteOuverte = false
    let miseAJour: Bool
    let modificationAdmin: Bool

    init(commerce: CommerceMintza? = nil, miseAJour: Bool? = nil, modificationAdmin: Bool = false) {
        self.miseAJour = miseAJour ?? (commerce != nil)
        self.modificationAdmin = modificationAdmin
        _modele = StateObject(wrappedValue: FormulaireCommerceViewModel(commerce: commerce))
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 12) {
                    Text("1").font(.caption.bold()).foregroundStyle(.white).frame(width: 27, height: 27).background(Color.vertMintza, in: Circle())
                    Text("Informations").font(.caption.weight(.medium))
                    Rectangle().fill(Color.traitMintza).frame(height: 1)
                    Image(systemName: modele.emplacementChoisi ? "checkmark.circle.fill" : "2.circle.fill").font(.title2).foregroundStyle(modele.emplacementChoisi ? Color.vertMintza : .secondary)
                    Text("Emplacement").font(.caption).foregroundStyle(.secondary)
                }.padding(.vertical, 8)
                ChampMintza(titre: "Nom du commerce") { TextField("Nom du commerce", text: $modele.commerce.nom) }
                ChampMintza(titre: "Catégorie") {
                    Picker("Catégorie", selection: $modele.commerce.categorie) {
                        ForEach(CategorieCommerce.allCases) { categorie in Label(LocalizedStringKey(categorie.rawValue), systemImage: categorie.icone).tag(categorie) }
                    }.labelsHidden().frame(maxWidth: .infinity, alignment: .leading)
                }
                ChampMintza(titre: "Adresse") { TextField("Numéro et rue", text: $modele.commerce.adresse).textContentType(.streetAddressLine1) }
                ChampMintza(titre: "Ville") { TextField("Ville", text: $modele.commerce.ville).textContentType(.addressCity) }
                ChampMintza(titre: "Horaires") { TextField("Lun–sam · 9 h–18 h", text: $modele.commerce.horaires, axis: .vertical).lineLimit(1...3) }
                ChampMintza(titre: "Accueil en euskara") {
                    TextField("Comment peut-on pratiquer l’euskara chez vous ?", text: $modele.commerce.pratique, axis: .vertical).lineLimit(3...6)
                }
                DisclosureGroup("Téléphone (facultatif)") {
                    TextField("Numéro de téléphone", text: $modele.commerce.telephone).keyboardType(.phonePad).padding(.top, 12)
                }.font(.subheadline).carteMintza()
                Button { carteOuverte = true } label: {
                    HStack {
                        Image(systemName: "mappin.and.ellipse")
                        Text(LocalizedStringKey(modele.emplacementChoisi ? "Modifier l’emplacement" : "Choisir sur la carte")).font(.subheadline.weight(.medium))
                        Spacer()
                        Image(systemName: modele.emplacementChoisi ? "checkmark.circle.fill" : "chevron.right")
                    }.carteMintza()
                }.buttonStyle(.plain)
                if modele.emplacementChoisi {
                    Text("Position choisie : \(modele.commerce.latitude.formatted(.number.precision(.fractionLength(5)))), \(modele.commerce.longitude.formatted(.number.precision(.fractionLength(5))))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button {
                    modele.envoyer(magasin: magasin, miseAJour: miseAJour, modificationAdmin: modificationAdmin)
                } label: { Text(LocalizedStringKey(modificationAdmin ? "Enregistrer les modifications" : "Envoyer ma demande")).frame(maxWidth: .infinity) }
                    .buttonStyle(StyleBoutonCapsulePrincipal()).disabled(modele.envoye)
                Text(LocalizedStringKey(modificationAdmin ? "La fiche publiée sera mise à jour immédiatement." : "Publication après validation. L’adresse ne déplace pas automatiquement le repère sur la carte."))
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: .infinity)
            }.padding(22).frame(maxWidth: 620).frame(maxWidth: .infinity)
        }.scrollDismissesKeyboard(.interactively).background(Color.fondMintza)
            .navigationTitle("Mon commerce").navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .toolbarBackground(Color.fondMintza, for: .navigationBar).toolbarBackground(.visible, for: .navigationBar)
            .sheet(isPresented: $carteOuverte) {
                NavigationStack {
                    VueChoixEmplacement(coordonnee: modele.commerce.coordonnee) { coordonnee in
                        modele.choisirEmplacement(latitude: coordonnee.latitude, longitude: coordonnee.longitude)
                    }
                }
            }
            .erreurMintza($modele.erreur)
            .alert(LocalizedStringKey(modificationAdmin ? "Fiche mise à jour" : "Demande envoyée"), isPresented: $modele.envoye) {
                Button("Terminé") { dismiss() }
            } message: { Text(LocalizedStringKey(modificationAdmin ? "Les modifications sont visibles sur la carte." : "Vous pouvez suivre son état dans votre espace commerçant.")) }
    }
}

struct VueChoixEmplacement: View {
    @Environment(\.dismiss) private var dismiss
    @State private var camera: MapCameraPosition
    @State private var centre: CLLocationCoordinate2D
    let choisir: (CLLocationCoordinate2D) -> Void
    init(coordonnee: CLLocationCoordinate2D, choisir: @escaping (CLLocationCoordinate2D) -> Void) {
        _camera = State(initialValue: .region(MKCoordinateRegion(center: coordonnee, span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025))))
        _centre = State(initialValue: coordonnee)
        self.choisir = choisir
    }
    var body: some View {
        VStack(spacing: 0) {
            Text("Déplacez la carte pour placer votre commerce sous le repère.").font(.subheadline).padding()
            Map(position: $camera)
                .onMapCameraChange(frequency: .onEnd) { centre = $0.region.center }
                .overlay { Image(systemName: "plus.circle.fill").font(.system(size: 36)).foregroundStyle(Color.vertMintza).allowsHitTesting(false) }
            Button { choisir(centre); dismiss() } label: { Text("Choisir cet emplacement").frame(maxWidth: .infinity) }
                .buttonStyle(StyleBoutonCapsulePrincipal()).padding()
        }.background(Color.fondMintza).navigationTitle("Emplacement").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Annuler") { dismiss() } } }
    }
}
