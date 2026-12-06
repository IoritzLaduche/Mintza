import SwiftUI

struct VueApprentissageDistant: View {
    @AppStorage("langueAppli") private var langueInterface = "fr"
    var racine = false
    @EnvironmentObject private var catalogue: CatalogueViewModel
    @EnvironmentObject private var magasin: SessionViewModel
    @StateObject private var modele = ApprentissageViewModel()
    private var lecons: [LeconDistante] { modele.lecons(catalogue.lecons) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VueEnTete()
                TitreMintza(titre: "Apprendre", sousTitre: "Le basque, à votre rythme")
                if let profil = magasin.profil, profil.positionnement != nil {
                    Text("Niveau conseillé : \(profil.niveauConseille)").font(.subheadline).foregroundStyle(.secondary)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(modele.niveaux, id: \.self) { valeur in
                            Button { modele.niveau = valeur } label: {
                                Text(valeur).font(.subheadline.weight(.medium)).frame(minWidth: 45, minHeight: 44)
                                    .background(modele.niveau == valeur ? Color.vertMintza : Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 16))
                                    .foregroundStyle(modele.niveau == valeur ? Color.white : Color.encreMintza)
                            }.buttonStyle(.plain).accessibilityAddTraits(modele.niveau == valeur ? .isSelected : [])
                        }
                    }
                }
                if catalogue.chargement && catalogue.lecons.isEmpty {
                    ProgressView("Chargement des leçons…").frame(maxWidth: .infinity).padding(.vertical, 40)
                }
                if let erreur = catalogue.erreur {
                    VueErreurCatalogue(message: erreur) { Task { await catalogue.charger(force: true) } }
                }
                if !catalogue.chargement && catalogue.erreur == nil && lecons.isEmpty {
                    ContentUnavailableView("Aucune leçon pour ce niveau", systemImage: "books.vertical", description: Text("De nouvelles leçons seront ajoutées prochainement."))
                }
                ForEach(lecons) { lecon in
                    NavigationLink { VueLeconDistante(lecon: lecon) } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "book.closed.fill").font(.title2).foregroundStyle(Color.vertMintza)
                                .frame(width: 60, height: 70).background(Color.vertDouxMintza, in: RoundedRectangle(cornerRadius: 16))
                            VStack(alignment: .leading, spacing: 6) {
                                Text(lecon.niveauLecon).font(.caption).foregroundStyle(.secondary)
                                Text(lecon.titreLecon).font(.headline).foregroundStyle(Color.encreMintza)
                                if let resultat = magasin.profil?.resultatsDistants?[String(lecon.id)] {
                                    Label("Terminé · \(resultat.bonnesReponses)/\(resultat.total)", systemImage: "checkmark.circle.fill")
                                        .font(.caption).foregroundStyle(Color.vertMintza)
                                }
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }.padding(12).background(Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain)
                }
            }.padding(22).frame(maxWidth: 620).frame(maxWidth: .infinity)
        }.background(Color.fondMintza).navigationTitle("Apprendre").navigationBarTitleDisplayMode(.inline)
            .toolbar(racine ? .hidden : .visible, for: .navigationBar)
            .onAppear { modele.initialiserNiveau(profil: magasin.profil) }
            .onChange(of: magasin.profil?.niveauConseille) { _, niveau in modele.niveau = niveau ?? "A1" }
            .task { await catalogue.charger() }
            .refreshable { await catalogue.charger(force: true) }
    }
}

struct VueErreurCatalogue: View {
    @AppStorage("langueAppli") private var langueInterface = "fr"
    let message: String
    let reessayer: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Connexion au catalogue", systemImage: "wifi.exclamationmark").font(.headline)
            MessageInterface(message).font(.subheadline)
            Button("Réessayer", action: reessayer).buttonStyle(.bordered)
        }.frame(maxWidth: .infinity, alignment: .leading).carteMintza()
    }
}

struct VueLeconDistante: View {
    @AppStorage("langueAppli") private var langueInterface = "fr"
    @StateObject private var modele = LeconViewModel()
    let lecon: LeconDistante
    @EnvironmentObject private var catalogue: CatalogueViewModel
    @State private var quizOuvert = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                IllustrationMintza(nom: "MintzaVocabulaire", hauteur: 200).clipShape(RoundedRectangle(cornerRadius: 22))
                Text(lecon.niveauLecon).font(.headline).foregroundStyle(Color.vertMintza)
                Text(lecon.titreLecon).font(.title.bold())
                if let description = lecon.descriptionLecon { Text(description) }
                if ["A1", "A2", "B1"].contains(lecon.niveauLecon) {
                    NavigationLink { VueRepetitionOrale(lecon: lecon) } label: {
                        Label("Écouter puis répéter", systemImage: "waveform")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }.buttonStyle(.bordered)
                }

                if modele.chargement {
                    ProgressView("Chargement des exercices…")
                } else if let erreur = modele.erreur {
                    VueErreurCatalogue(message: erreur) { Task { await modele.charger(idLecon: lecon.id, service: catalogue.service) } }
                } else if modele.exercices.isEmpty {
                    ContentUnavailableView("Cette leçon se prépare", systemImage: "books.vertical", description: Text("Elle ne contient pas encore d’exercice."))
                } else {
                    Label("\(modele.exercices.count) exercices", systemImage: "list.bullet.rectangle").foregroundStyle(.secondary)
                    Button { quizOuvert = true } label: {
                        Label("Commencer", systemImage: "play.fill").frame(maxWidth: .infinity)
                    }.buttonStyle(StyleBoutonCapsulePrincipal())
                }
            }.padding(22).frame(maxWidth: 620).frame(maxWidth: .infinity)
        }.background(Color.fondMintza)
            .navigationTitle("Votre leçon").navigationBarTitleDisplayMode(.inline).toolbar(.visible, for: .navigationBar)
            .task { await modele.charger(idLecon: lecon.id, service: catalogue.service) }
            .fullScreenCover(isPresented: $quizOuvert) {
                NavigationStack { VueExercicesDistants(lecon: lecon, exercices: modele.exercices) }
                    .tint(.vertMintza).foregroundStyle(Color.encreMintza)
            }
    }

}

struct VueExercicesDistants: View {
    @AppStorage("langueAppli") private var langueInterface = "fr"
    @StateObject private var modele: ExercicesViewModel
    let lecon: LeconDistante
    let exercices: [ExerciceDistant]
    @EnvironmentObject private var magasin: SessionViewModel
    @Environment(\.dismiss) private var fermer
    @State private var quitter = false

    init(lecon: LeconDistante, exercices: [ExerciceDistant]) {
        self.lecon = lecon
        self.exercices = exercices
        _modele = StateObject(wrappedValue: ExercicesViewModel(lecon: lecon, exercices: exercices))
    }

    var body: some View {
        ScrollViewReader { defilement in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Color.clear.frame(height: 1).id("haut")
                    if modele.termine { resultat }
                    else if let exercice = modele.exercice {
                        Text("Exercice \(modele.index + 1) sur \(exercices.count)").font(.subheadline)
                        ProgressView(value: Double(modele.index + 1), total: Double(exercices.count)).tint(.vertMintza)
                        // Le texte fourni par l’API est toujours affiché comme texte littéral.
                        Text(exercice.libelleExo).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                        contenu(exercice)
                        if modele.corrige {
                            VStack(alignment: .leading, spacing: 12) {
                                Label(LocalizedStringKey(modele.bonneReponse ? "Bonne réponse !" : "À retenir"), systemImage: modele.bonneReponse ? "checkmark.circle.fill" : "lightbulb.fill").font(.headline)
                                if !modele.bonneReponse { Text(exercice.correctionLisible).font(.body.weight(.semibold)) }
                                if let explication = exercice.explicationExo { Text(explication).font(.subheadline) }
                            }.frame(maxWidth: .infinity, alignment: .leading).carteMintza()
                                .accessibilityElement(children: .combine)
                        }
                    }
                }.padding(24).frame(maxWidth: 620).frame(maxWidth: .infinity)
            }.background(Color.fondMintza)
                .onChange(of: modele.index) { _, _ in defilement.scrollTo("haut", anchor: .top) }
                .onChange(of: modele.termine) { _, _ in defilement.scrollTo("haut", anchor: .top) }
        }
        .safeAreaInset(edge: .bottom) {
            if !modele.termine && modele.exercice != nil {
                Button { modele.avancer(magasin: magasin) } label: {
                    Text(LocalizedStringKey(modele.corrige ? (modele.index + 1 == exercices.count ? "Voir mon résultat" : "Exercice suivant") : "Vérifier"))
                        .frame(maxWidth: .infinity)
                }.buttonStyle(StyleBoutonCapsulePrincipal()).disabled(!modele.reponseComplete)
                    .padding(22).background(Color.fondMintza)
            }
        }
        .navigationTitle(lecon.niveauLecon).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { if modele.termine { fermer() } else { quitter = true } } label: {
                    Image(systemName: "xmark").frame(width: 44, height: 44)
                }.accessibilityLabel("Quitter les exercices")
            }
        }
        .confirmationDialog("Quitter cette tentative ? Les réponses en cours ne seront pas enregistrées.", isPresented: $quitter, titleVisibility: .visible) {
            Button("Quitter", role: .destructive) { fermer() }
        }
    }

    @ViewBuilder
    private func contenu(_ exercice: ExerciceDistant) -> some View {
        switch exercice.typeExo {
        case .qcm:
            boutonsChoix(exercice.contenuExo.choix ?? [])
        case .phrase_trou:
            Text(exercice.contenuExo.phrase ?? "").font(.title3).carteMintza()
            boutonsChoix(exercice.contenuExo.choix ?? [])
        case .dialogue:
            Text(exercice.contenuExo.situation ?? "").font(.subheadline).foregroundStyle(.secondary)
            Text(exercice.contenuExo.replique ?? "").font(.title3).carteMintza()
            boutonsChoix(exercice.contenuExo.choix ?? [])
        case .comprehension_ecrite:
            Text(exercice.contenuExo.texte ?? "").font(.body).lineSpacing(5).carteMintza()
            boutonsChoix(exercice.contenuExo.choix ?? [])
        case .vrai_faux:
            Text(exercice.contenuExo.affirmation ?? "").font(.title3).carteMintza()
            bouton(TraductionMintza.texte("Vrai", langue: langueInterface), selectionne: modele.valeur == true) { modele.choisirValeur(true) }
            bouton(TraductionMintza.texte("Faux", langue: langueInterface), selectionne: modele.valeur == false) { modele.choisirValeur(false) }
        case .association:
            associations(exercice)
        case .ordre_mots:
            ordreMots(exercice)
        }
    }

    private func boutonsChoix(_ elements: [ElementExercice]) -> some View {
        VStack(spacing: 12) {
            ForEach(elements) { element in
                bouton(element.texte, selectionne: modele.choix == element.id) { modele.choisir(element.id) }
            }
        }
    }

    private func bouton(_ texte: String, selectionne: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(texte).multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Image(systemName: selectionne ? "checkmark.circle.fill" : "circle")
            }.padding(18).frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                .background(selectionne ? Color.vertDouxMintza : Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(selectionne ? Color.vertMintza : Color.traitMintza, lineWidth: 1))
        }.buttonStyle(.plain).disabled(modele.corrige).accessibilityAddTraits(selectionne ? .isSelected : [])
    }

    private func associations(_ exercice: ExerciceDistant) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Touchez un élément à gauche, puis son correspondant à droite.").font(.subheadline).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 12) {
                    ForEach(exercice.contenuExo.gauche ?? []) { element in
                        Button { modele.activerGauche(element.id) } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(element.texte)
                                if let cible = modele.correspondant(element.id, exercice: exercice) {
                                    Text("→ \(cible.texte)").font(.caption).foregroundStyle(Color.vertMintza)
                                }
                            }.frame(maxWidth: .infinity, minHeight: 64, alignment: .leading).padding(12)
                                .background(modele.gaucheActive == element.id ? Color.vertDouxMintza : Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 16))
                                .overlay(RoundedRectangle(cornerRadius: 16).stroke(modele.gaucheActive == element.id ? Color.vertMintza : Color.traitMintza))
                        }.buttonStyle(.plain).disabled(modele.corrige)
                            .accessibilityAddTraits(modele.gaucheActive == element.id ? .isSelected : [])
                    }
                }.frame(maxWidth: .infinity)
                VStack(spacing: 12) {
                    ForEach(exercice.contenuExo.droite ?? []) { element in
                        Button {
                            modele.associer(element.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(element.texte)
                                if modele.paires.values.contains(element.id) { Image(systemName: "link").foregroundStyle(Color.vertMintza) }
                            }.frame(maxWidth: .infinity, minHeight: 64, alignment: .leading).padding(12)
                                .background(Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 16))
                        }.buttonStyle(.plain).disabled(modele.corrige || modele.gaucheActive == nil)
                    }
                }.frame(maxWidth: .infinity)
            }
            Text("\(modele.paires.count) / \(exercice.contenuExo.gauche?.count ?? 0) associations").font(.caption).foregroundStyle(.secondary)
            Button("Recommencer les associations") { modele.effacerAssociations() }.disabled(modele.corrige || modele.paires.isEmpty)
        }
    }

    private func ordreMots(_ exercice: ExerciceDistant) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Touchez les groupes dans l’ordre. Touchez un groupe choisi pour le retirer.").font(.subheadline).foregroundStyle(.secondary)
            if modele.ordre.isEmpty { Text("Votre phrase apparaîtra ici.").foregroundStyle(.secondary).carteMintza() }
            ForEach(Array(modele.ordre.enumerated()), id: \.element) { position, identifiant in
                if let mot = exercice.contenuExo.mots?.first(where: { $0.id == identifiant }) {
                    Button { modele.retirerMot(identifiant) } label: {
                        HStack { Text("\(position + 1).").foregroundStyle(.secondary); Text(mot.texte); Spacer(); Image(systemName: "minus.circle") }
                            .padding(14).background(Color.vertDouxMintza, in: RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(.plain).disabled(modele.corrige).accessibilityLabel("Retirer \(mot.texte)")
                }
            }
            ForEach(modele.motsDisponibles(exercice)) { mot in
                bouton(mot.texte, selectionne: false) { modele.ajouterMot(mot.id) }
            }
            Button("Tout effacer") { modele.effacerOrdre() }.disabled(modele.corrige || modele.ordre.isEmpty)
        }
    }

    private var resultat: some View {
        VStack(spacing: 24) {
            Image(systemName: "hands.clap.fill").font(.system(size: 70)).foregroundStyle(Color.vertMintza)
            Text("Oso ongi !").font(.largeTitle.bold())
            Text("\(modele.score) / \(exercices.count)").font(.system(size: 52, weight: .bold, design: .rounded))
            Text("Chaque échange commence par quelques mots.").multilineTextAlignment(.center)
            if let erreurSauvegarde = modele.erreurSauvegarde {
                MessageInterface(erreurSauvegarde).foregroundStyle(Color.rougeMintza)
                Button("Réessayer la sauvegarde") { modele.enregistrer(magasin: magasin) }
            } else {
                Text(LocalizedStringKey(magasin.profil == nil ? "Mode invité : ce résultat n’est pas enregistré." : "Meilleur résultat enregistré sur cet iPhone."))
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            Button("Recommencer") {
                modele.recommencer()
            }.buttonStyle(.bordered)
            Button { fermer() } label: { Text("Terminer la leçon").frame(maxWidth: .infinity) }.buttonStyle(StyleBoutonCapsulePrincipal())
        }.frame(maxWidth: .infinity).padding(.vertical, 30)
    }
}
