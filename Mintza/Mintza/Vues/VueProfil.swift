import SwiftUI

struct VueProfil: View {
    var racine = false
    @EnvironmentObject private var magasin: SessionViewModel
    @StateObject private var modele = ProfilViewModel()
    @State private var deconnexion = false
    @State private var positionnementOuvert = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VueEnTete()
                TitreMintza(titre: "Ma progression")
                if let profil = magasin.profil {
                    HStack(spacing: 16) {
                        Text(profil.initiales)
                            .font(.title2.bold()).frame(width: 64, height: 64).background(Color.vertDouxMintza, in: Circle())
                        VStack(alignment: .leading, spacing: 6) {
                            Text(profil.nomComplet)
                                .font(.headline).fixedSize(horizontal: false, vertical: true)
                            if profil.demonstration {
                                Text("Profil de démonstration").font(.subheadline).foregroundStyle(.secondary)
                            } else {
                                if !profil.email.isEmpty {
                                    Text(profil.email).font(.subheadline).foregroundStyle(.secondary)
                                        .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                                }
                                Text(LocalizedStringKey(profil.role.rawValue)).font(.caption.weight(.medium)).foregroundStyle(Color.vertMintza)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Niveau conseillé : \(profil.niveauConseille)").font(.headline)
                        Button("Faire ou refaire le test de positionnement") { positionnementOuvert = true }
                            .font(.subheadline).frame(minHeight: 44)
                    }.carteMintza()
                    if !magasin.estApercu { VueSynchronisationCompte() }
                    TableauProgressionMintza()
                    VStack(spacing: 0) {
                        NavigationLink { VueModifierProfil(profil: profil) } label: { ligne("Modifier mon profil", icone: "person") }
                        if !magasin.estApercu {
                            Divider()
                            NavigationLink { VueMethodesConnexion() } label: { ligne("Méthodes de connexion", icone: "key") }
                        }
                        Divider()
                        NavigationLink { VueFavoris() } label: { ligne("Mes favoris", icone: "heart") }
                        if magasin.peutGererCommerces {
                            Divider()
                            NavigationLink { VueEspaceCommercant() } label: { ligne("Espace commerçant", icone: "storefront") }
                        }
                        if magasin.estAdmin {
                            Divider()
                            NavigationLink { VueAdministration() } label: { ligne("Administration", icone: "checkmark.shield") }
                        }
                        Divider()
                        NavigationLink { VueParametres() } label: { ligne("Paramètres", icone: "gearshape") }
                    }.buttonStyle(.plain).padding(.horizontal, 16).background(Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 20))
                }
            }.padding(22).frame(maxWidth: 620).frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $positionnementOuvert) {
            if let profil = magasin.profil {
                NavigationStack { VuePositionnement(profilID: profil.id, obligatoire: false).id(profil.id) }
                    .environmentObject(magasin).tint(.vertMintza)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if magasin.profil != nil {
                Button(role: .destructive) { deconnexion = true } label: {
                    Text("Se déconnecter")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.rougeMintza)
                .background(Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.rougeMintza.opacity(0.2)))
                .accessibilityIdentifier("profil-deconnexion")
                .frame(maxWidth: 576)
                .padding(.horizontal, 22).padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(Color.fondMintza)
            }
        }
        .background(Color.fondMintza).toolbar(racine ? .hidden : .visible, for: .navigationBar).erreurMintza($modele.erreur)
            .confirmationDialog("Se déconnecter ?", isPresented: $deconnexion, titleVisibility: .visible) {
                Button("Se déconnecter", role: .destructive) { modele.deconnecter(magasin: magasin) }
            }
    }
    private func ligne(_ titre: String, icone: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icone).frame(width: 24).foregroundStyle(.secondary)
            Text(LocalizedStringKey(titre)).font(.subheadline.weight(.medium))
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
        }.padding(.vertical, 16).contentShape(Rectangle())
    }
}

struct TableauProgressionMintza: View {
    @EnvironmentObject private var magasin: SessionViewModel
    @EnvironmentObject private var catalogue: CatalogueViewModel
    @StateObject private var modele = ProgressionViewModel()
    @Environment(\.locale) private var locale
    private var jours: Int { modele.joursActifs(profil: magasin.profil) }
    private var semaine: [Date] { CalendrierActivite.semaine() }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                StatistiqueMintza(valeur: "\(magasin.xp)", titre: "XP", icone: "star.fill", couleur: .orange)
                StatistiqueMintza(valeur: "\(magasin.nombreLeconsTerminees)", titre: "Leçons", icone: "book.fill")
                StatistiqueMintza(valeur: "\(jours)", titre: "Jours actifs", icone: "flame.fill", couleur: .orange)
            }
            VStack(alignment: .leading, spacing: 14) {
                Text("Activité cette semaine").font(.subheadline.bold())
                HStack {
                    ForEach(semaine, id: \.self) { jour in
                        let actif = (magasin.profil?.activites[SessionViewModel.cleJour(jour)] ?? 0) > 0
                        VStack(spacing: 10) {
                            Text(jour.formatted(.dateTime.weekday(.narrow).locale(locale))).font(.caption).foregroundStyle(.secondary)
                            Image(systemName: actif ? "checkmark.circle.fill" : "circle").foregroundStyle(actif ? Color.vertMintza : Color.traitMintza)
                        }.frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(jour.formatted(date: .complete, time: .omitted)) : \(actif ? "leçon terminée" : "aucune leçon")")
                    }
                }
            }.carteMintza()
            VStack(alignment: .leading, spacing: 14) {
                Text("Mes réussites").font(.subheadline.bold())
                HStack(alignment: .top, spacing: 12) {
                    badge("Premiers mots", detail: "Votre premier point en euskara.", icone: "bubble.left.fill", couleur: .rougeMintza, obtenu: magasin.xp > 0)
                    badge("Sans faute", detail: "Une leçon réussie sans erreur !", icone: "star.fill", couleur: .vertMintza, obtenu: magasin.sansFaute)
                }
            }.carteMintza()
            if let profil = magasin.profil {
                VStack(spacing: 14) {
                    HStack {
                        Label("Mon objectif", systemImage: "target").font(.subheadline.bold())
                        Spacer()
                        Text("\(profil.objectif) leçon(s) par jour").font(.caption)
                    }
                    HStack(spacing: 24) {
                        Button { modele.changerObjectif(profil.objectif - 1, profil: profil, magasin: magasin) } label: { Image(systemName: "minus").frame(width: 44, height: 44).background(Color.fondMintza, in: Circle()) }.disabled(profil.objectif <= 1).accessibilityLabel("Diminuer l’objectif")
                        Text("\(profil.objectif)").font(.title3.bold())
                        Button { modele.changerObjectif(profil.objectif + 1, profil: profil, magasin: magasin) } label: { Image(systemName: "plus").frame(width: 44, height: 44).background(Color.fondMintza, in: Circle()) }.disabled(profil.objectif >= 5).accessibilityLabel("Augmenter l’objectif")
                    }.buttonStyle(.plain)
                }.carteMintza()
            }
            DisclosureGroup("Mes meilleurs scores") {
                VStack(spacing: 14) {
                    ForEach(modele.leconsTerminees(catalogue.lecons, profil: magasin.profil)) { lecon in
                        NavigationLink { VueLeconDistante(lecon: lecon) } label: {
                            if let resultat = magasin.profil?.resultatsDistants?[String(lecon.id)] {
                                HStack { Text(lecon.titreLecon); Spacer(); Text("\(resultat.bonnesReponses)/\(resultat.total)") }.font(.subheadline)
                            }
                        }
                    }
                    ForEach(LeconMintza.toutes) { lecon in
                        NavigationLink { VueLecon(lecon: lecon) } label: {
                            HStack { Text(LocalizedStringKey(lecon.titre)); Spacer(); Text(magasin.profil?.scores[lecon.id].map { "\($0)/5" } ?? "—") }.font(.subheadline)
                        }
                    }
                }.padding(.top, 14)
            }.font(.subheadline).carteMintza()
        }.erreurMintza($modele.erreur)
    }
    private func badge(_ titre: String, detail: String, icone: String, couleur: Color, obtenu: Bool) -> some View {
        VStack(spacing: 10) {
            Image(systemName: obtenu ? icone : "lock.fill").font(.title2).foregroundStyle(obtenu ? .white : .secondary)
                .frame(width: 56, height: 56).background(obtenu ? couleur : Color.traitMintza, in: Circle())
                .overlay(Circle().stroke(couleur.opacity(obtenu ? 0.25 : 0), lineWidth: 5))
            Text(LocalizedStringKey(titre)).font(.caption.bold())
            Text(LocalizedStringKey(obtenu ? detail : "À débloquer")).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(.vertical, 10)
    }

}

struct VueModifierProfil: View {
    @StateObject private var modele: ModifierProfilViewModel
    @EnvironmentObject private var magasin: SessionViewModel
    @Environment(\.dismiss) private var dismiss

    init(profil: ProfilMintza) {
        _modele = StateObject(wrappedValue: ModifierProfilViewModel(profil: profil))
    }
    var body: some View {
        Form {
            Section("Informations personnelles") {
                TextField("Prénom", text: $modele.prenom)
                TextField("Nom", text: $modele.nom)
            }
            Section("Mon rythme") { Stepper("\(modele.objectif) leçon(s) par jour", value: $modele.objectif, in: 1...5) }
            Button("Enregistrer") {
                if modele.enregistrer(magasin: magasin) { dismiss() }
            }
        }.fondFormulaireMintza().toolbar(.visible, for: .navigationBar).navigationTitle("Modifier mon profil").navigationBarTitleDisplayMode(.inline).erreurMintza($modele.erreur)
    }
}

struct VueProgression: View {
    var body: some View {
        ScrollView { TableauProgressionMintza().padding(22).frame(maxWidth: 620).frame(maxWidth: .infinity) }
            .background(Color.fondMintza).navigationTitle("Ma progression").navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
    }
}

struct VueFavoris: View {
    @StateObject private var modele = ProfilViewModel()
    @EnvironmentObject private var magasin: SessionViewModel
    private var favoris: [CommerceMintza] { modele.favoris(etat: magasin.etat, profil: magasin.profil) }
    var body: some View {
        Group {
            if favoris.isEmpty {
                ContentUnavailableView("Aucun favori", systemImage: "heart", description: Text("Ouvrez une fiche depuis la carte et touchez le cœur pour la retrouver ici."))
            } else {
                List(favoris) { commerce in
                    NavigationLink { VueFicheCommerce(commerceID: commerce.id) } label: { LigneCommerce(commerce: commerce) }
                }
            }
        }.fondFormulaireMintza().toolbar(.visible, for: .navigationBar).navigationTitle("Mes favoris")
    }
}

struct VueParametres: View {
    @AppStorage("langueAppli") private var langue = "fr"
    var body: some View {
        Form {
            Section("Langue de l’interface") {
                Picker("Langue", selection: $langue) { Text("Français").tag("fr"); Text("Euskara").tag("eu") }
                Text("L’interface est disponible en français et en basque. Les exercices conservent leur langue pédagogique.").font(.footnote).foregroundStyle(.secondary)
            }
            Section("À propos de Mintza") {
                Text("Apprendre, pratiquer, fédérer.").font(.headline)
                Text("Un projet étudiant ISA NUM pour rapprocher l’apprentissage de l’euskara des échanges du quotidien dans le Pays Basque.")
                LabeledContent("Version", value: "Prototype 1.0")
            }
            Section("Données et confidentialité") {
                Text("Comptes, scores, favoris et demandes sont enregistrés sur cet appareil. Les mots de passe sont conservés dans le trousseau iOS. Aucun serveur de comptes n’est connecté.")
                Text("Les quatre commerces initiaux sont fictifs et servent à la démonstration. Le fond de carte et les itinéraires utilisent les services Apple et peuvent nécessiter Internet.")
                Text("L’accès à votre position est facultatif et demandé uniquement lorsque vous touchez le bouton de localisation sur la carte.")
            }
        }.fondFormulaireMintza().toolbar(.visible, for: .navigationBar).navigationTitle("Paramètres").navigationBarTitleDisplayMode(.inline)
    }
}
