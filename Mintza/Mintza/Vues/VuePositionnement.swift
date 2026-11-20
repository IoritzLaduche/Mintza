import SwiftUI

struct VuePositionnement: View {
    let profilID: UUID
    var obligatoire = true
    @EnvironmentObject private var magasin: SessionViewModel
    @Environment(\.dismiss) private var fermer
    @Environment(\.locale) private var langue
    @Environment(\.scenePhase) private var phase
    @StateObject private var modele = PositionnementViewModel()
    @State private var repriseVerifiee = false
    @State private var repriseImpossible = false
    private var basque: Bool { langue.language.languageCode?.identifier == "eu" }

    var body: some View {
        ScrollViewReader { defilement in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Color.clear.frame(height: 1).id("haut")
                    if let resultat = modele.resultat { bilan(resultat) }
                    else if !modele.commence { introduction }
                    else if let question = modele.question {
                        HStack {
                            Text("Question \(modele.index + 1)").font(.subheadline)
                            Spacer()
                            Text(verbatim: question.niveau).font(.headline).foregroundStyle(Color.vertMintza)
                        }
                        if modele.confirmation {
                            Text("Quelques questions pour confirmer ce palier.").font(.footnote).foregroundStyle(.secondary)
                        }
                        Text(verbatim: question.texte).font(.body).lineSpacing(5)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(18)
                            .background(Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 18))
                        Text(verbatim: basque ? question.enonce : question.enonceFrancais)
                            .font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                        ForEach(modele.choixAffiches) { choix in
                            Button { modele.selection = choix.id } label: {
                                HStack(spacing: 14) {
                                    Text(verbatim: choix.texte).multilineTextAlignment(.leading)
                                    Spacer(minLength: 4)
                                    Image(systemName: modele.selection == choix.id ? "checkmark.circle.fill" : "circle")
                                }.padding(18).frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                                    .background(modele.selection == choix.id ? Color.vertDouxMintza : Color.surfaceMintza,
                                                in: RoundedRectangle(cornerRadius: 18))
                            }.buttonStyle(.plain).accessibilityAddTraits(modele.selection == choix.id ? .isSelected : [])
                        }
                        Button { modele.avancer() } label: { Text("Continuer").frame(maxWidth: .infinity) }
                            .buttonStyle(StyleBoutonCapsulePrincipal()).disabled(modele.selection == nil)
                        Button("Je ne sais pas") { modele.avancer(inconnue: true) }
                            .frame(maxWidth: .infinity, minHeight: 44)
                        Text("Vous pouvez interrompre le test et le reprendre sur cet appareil.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if let erreur = modele.erreurSauvegarde {
                        MessageInterface(erreur).foregroundStyle(Color.rougeMintza)
                        if modele.resultat == nil {
                            Button("Réessayer la sauvegarde") { sauvegarder() }
                        }
                    }
                }.padding(22).frame(maxWidth: 620).frame(maxWidth: .infinity)
            }.background(Color.fondMintza)
                .onChange(of: modele.index) { _, _ in
                    sauvegarder()
                    defilement.scrollTo("haut", anchor: .top)
                }
                .onChange(of: modele.commence) { _, _ in sauvegarder() }
                .onChange(of: modele.resultat != nil) { _, _ in defilement.scrollTo("haut", anchor: .top) }
        }
        .navigationTitle("Test de positionnement").navigationBarTitleDisplayMode(.inline)
        .interactiveDismissDisabled(obligatoire)
        .onAppear {
            guard !repriseVerifiee else { return }
            repriseVerifiee = true
            if magasin.profil?.id == profilID, let brouillon = magasin.profil?.positionnementEnCours {
                repriseImpossible = !modele.reprendre(brouillon)
            }
        }
        .onChange(of: phase) { _, nouvellePhase in if nouvellePhase != .active { sauvegarder() } }
        .toolbar {
            if !obligatoire { ToolbarItem(placement: .topBarLeading) { Button("Annuler") { sauvegarder(); fermer() } } }
        }
    }

    private func sauvegarder() { modele.sauvegarderBrouillon(pour: profilID, dans: magasin) }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "target").font(.system(size: 48)).foregroundStyle(Color.vertMintza).accessibilityHidden(true)
            Text("Trouvons votre point de départ").font(.title.bold())
            Text("Le test commence en A1 et s’adapte à vos réponses, jusqu’à C2. Entre 4 et 48 questions, avec des confirmations si nécessaire.")
            Text("Répondez sans aide. Choisissez « Je ne sais pas » plutôt que de répondre au hasard.").foregroundStyle(.secondary)
            Text("Estimation de compréhension écrite et de formes en contexte. L’oral et la production écrite ne sont pas évalués. Ce résultat n’est pas une certification CECRL.")
                .font(.footnote).foregroundStyle(.secondary)
            if repriseImpossible {
                Text("Le test a changé ou la reprise est impossible. Commencez une nouvelle tentative.").foregroundStyle(.secondary)
            }
            if let erreur = modele.erreurChargement { MessageInterface(erreur).foregroundStyle(Color.rougeMintza) }
            Button { modele.commencer() } label: { Text("Commencer le test").frame(maxWidth: .infinity) }
                .buttonStyle(StyleBoutonCapsulePrincipal()).disabled(modele.test == nil)
            Button("Je débute : commencer en A1") { modele.debuter() }.frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    private func bilan(_ resultat: ResultatPositionnement) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Votre point de départ").font(.title.bold())
            Text(verbatim: resultat.niveauRecommande)
                .font(.system(size: 60, weight: .bold, design: .rounded)).foregroundStyle(Color.vertMintza)
            Text("Niveau conseillé : \(resultat.niveauRecommande)").font(.headline)
            if let maitrise = resultat.niveauMaitrise {
                Text("Palier étayé à l’écrit : \(maitrise)")
            } else {
                Text("Palier maîtrisé non établi : commencez par les bases en A1.")
            }
            Text("Vous pouvez explorer tous les niveaux et refaire ce test depuis votre profil.").foregroundStyle(.secondary)
            if !resultat.debutant {
                ForEach(EvaluationPositionnement.niveaux, id: \.self) { niveau in
                    HStack {
                        Text(verbatim: niveau)
                        Spacer()
                        if let total = resultat.nombreQuestions(pour: niveau) {
                            Text(verbatim: "\(resultat.scores[niveau, default: 0]) / \(total)")
                        } else { Text("Non évalué").foregroundStyle(.secondary) }
                    }
                }
                Text("Le premier palier à travailler détermine le niveau conseillé. Une confirmation exige 6 bonnes réponses sur 8 et au moins une réussite dans chaque compétence.")
                    .font(.footnote).foregroundStyle(.secondary)
                if resultat.profilHeterogene == true {
                    Text("Vos réponses varient fortement entre les deux séries. Cette orientation reste à confirmer.").foregroundStyle(Color.rougeMintza)
                }
                DisclosureGroup("Voir les réponses et les explications") {
                    ForEach(modele.corrections, id: \.question.id) { correction in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(verbatim: correction.question.niveau).font(.caption.bold())
                            Text(LocalizedStringKey(correction.question.competence.titre)).font(.caption)
                            Text(verbatim: correction.question.texte).font(.callout)
                            Text(verbatim: basque ? correction.question.enonce : correction.question.enonceFrancais).font(.headline)
                            if let choix = correction.question.choix.first(where: { $0.id == correction.reponse.choixID }) {
                                Text("Votre réponse").font(.caption)
                                Text(verbatim: choix.texte)
                            } else { Text("Je ne sais pas") }
                            Text("Réponse attendue").font(.caption)
                            Text(verbatim: correction.question.choix.first(where: { $0.id == correction.question.reponseID })?.texte ?? "")
                            Text(verbatim: basque ? correction.question.explicationBasque : correction.question.explication)
                                .foregroundStyle(.secondary)
                        }.padding(.vertical, 12)
                        Divider()
                    }
                }
            }
            Text("Estimation de compréhension écrite et de formes en contexte. L’oral et la production écrite ne sont pas évalués. Ce résultat n’est pas une certification CECRL.")
                .font(.footnote).foregroundStyle(.secondary)
            Text("Les seuils sont des choix pédagogiques à valider. Le test n’est pas étalonné.").font(.footnote).foregroundStyle(.secondary)
            Button {
                if modele.enregistrer(pour: profilID, dans: magasin) { fermer() }
            } label: { Text("Enregistrer et commencer").frame(maxWidth: .infinity) }
                .buttonStyle(StyleBoutonCapsulePrincipal())
        }
    }
}
