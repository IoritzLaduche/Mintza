import SwiftUI

struct VueRepetitionOrale: View {
    let lecon: LeconDistante
    @EnvironmentObject private var magasin: SessionViewModel
    @Environment(\.locale) private var langue
    @Environment(\.scenePhase) private var scene
    @Environment(\.dismiss) private var fermer
    @StateObject private var modele: RepetitionOraleViewModel
    @State private var action: Task<Void, Never>?
    @State private var confirmerPassage = false
    private var basque: Bool { langue.language.languageCode?.identifier == "eu" }

    init(lecon: LeconDistante) {
        self.lecon = lecon
        _modele = StateObject(wrappedValue: RepetitionOraleViewModel(
            idLecon: lecon.id, service: ServiceRepetitionOrale(), audio: AudioRepetition()))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if magasin.estApercu {
                    ContentUnavailableView("Lancez l’application pour vous entraîner", systemImage: "waveform",
                        description: Text("L’aperçu ne lance pas le microphone ni le service vocal."))
                } else if !magasin.accesConnecte {
                    ContentUnavailableView("Connectez-vous pour vous entraîner", systemImage: "person.crop.circle")
                } else if modele.phase == .chargement {
                    ProgressView("Chargement des phrases…").frame(maxWidth: .infinity).padding(.vertical, 40)
                } else if modele.phase == .terminee {
                    bilan
                } else if let exercice = modele.exercice {
                    HStack {
                        Text("Phrase \(modele.index + 1) sur \(modele.exercices.count)").font(.subheadline)
                        Spacer()
                        Text(verbatim: exercice.niveau).font(.headline).foregroundStyle(Color.vertMintza)
                    }
                    ProgressView(value: Double(modele.index + 1), total: Double(modele.exercices.count)).tint(.vertMintza)
                    Text(verbatim: basque ? exercice.consigneEU : exercice.consigneFR).font(.title2.bold())
                    VStack(alignment: .leading, spacing: 12) {
                        Text(verbatim: exercice.phrase).font(.title3.weight(.semibold))
                        if !basque { Text(verbatim: exercice.traduction).foregroundStyle(.secondary) }
                    }.frame(maxWidth: .infinity, alignment: .leading).carteMintza()
                    Button { lancer { await modele.ecouterReference() } } label: {
                        Label(modele.phase == .ecoute ? "Lecture en cours…" : "Écouter le modèle", systemImage: "speaker.wave.2.fill")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }.buttonStyle(.bordered).disabled(!modele.disponible)
                    if !modele.referenceEcoutee {
                        Text("Écoutez la phrase avant de vous enregistrer.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if modele.phase == .enregistrement {
                        VStack(spacing: 12) {
                            Label("Enregistrement · \(modele.secondes) / \(exercice.dureeMaxSecondes) s", systemImage: "waveform")
                                .foregroundStyle(Color.rougeMintza).monospacedDigit()
                            Button { modele.arreterEnregistrement() } label: {
                                Label("Arrêter l’enregistrement", systemImage: "stop.circle.fill").frame(maxWidth: .infinity)
                            }.buttonStyle(StyleBoutonCapsulePrincipal())
                        }
                    } else {
                        Button { lancer { await modele.commencerEnregistrement() } } label: {
                            Label(modele.enregistrement == nil ? "Enregistrer ma voix" : "Recommencer l’enregistrement", systemImage: "mic.fill")
                                .frame(maxWidth: .infinity)
                        }.buttonStyle(StyleBoutonCapsulePrincipal()).disabled(!modele.peutEnregistrer)
                    }
                    if modele.phase == .autorisation { ProgressView("Autorisation du microphone…") }
                    if modele.enregistrement != nil && modele.disponible {
                        Button { lancer { await modele.reecouter() } } label: {
                            Label("Réécouter ma voix", systemImage: "play.circle").frame(maxWidth: .infinity, minHeight: 44)
                        }.buttonStyle(.bordered)
                        if modele.resultat == nil {
                            Button { lancer { await modele.envoyer() } } label: {
                                Label("Envoyer pour reconnaître les mots", systemImage: "paperplane.fill").frame(maxWidth: .infinity)
                            }.buttonStyle(StyleBoutonCapsulePrincipal()).disabled(!modele.peutEnvoyer)
                        }
                    }
                    if modele.phase == .reecoute { ProgressView("Lecture en cours…") }
                    if modele.phase == .envoi { ProgressView("Reconnaissance des mots…").frame(maxWidth: .infinity).padding() }
                    if let resultat = modele.resultat {
                        VStack(alignment: .leading, spacing: 12) {
                            if let evaluation = resultat.evaluation {
                                Text("Prononciation estimée").font(.headline)
                                Text(verbatim: "\(evaluation.pourcentage) %")
                                    .font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
                                Text("Comparaison des mots reconnus").font(.subheadline).foregroundStyle(.secondary)
                                ProgressView(value: Double(evaluation.pourcentage), total: 100).tint(.vertMintza)
                                    .accessibilityLabel(Text("Prononciation estimée"))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Mots remplacés : \(evaluation.substitutions)")
                                    Text("Mots oubliés : \(evaluation.omissions)")
                                    Text("Mots ajoutés : \(evaluation.ajouts)")
                                }.font(.subheadline).foregroundStyle(.secondary)
                                Divider()
                            } else {
                                Text("Le serveur ne fournit pas encore de pourcentage.").font(.footnote).foregroundStyle(.secondary)
                            }
                            Label(resultat.reconnue ? "La phrase a été reconnue !" : "Voici ce que nous avons compris",
                                  systemImage: resultat.reconnue ? "checkmark.circle.fill" : "ear")
                                .font(.headline).foregroundStyle(Color.vertMintza)
                            if resultat.transcription.isEmpty {
                                Text("Aucune parole reconnue. Vous pouvez réessayer.")
                            } else {
                                Text(verbatim: resultat.transcription).textSelection(.enabled)
                            }
                            if !resultat.reconnue {
                                Text("Une différence peut venir de la reconnaissance. Réécoutez et essayez à nouveau.")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).carteMintza()
                        if resultat.reconnue {
                            Button("Continuer l’entraînement") { modele.suivante() }
                                .buttonStyle(StyleBoutonCapsulePrincipal()).frame(maxWidth: .infinity)
                        }
                    }
                    if modele.disponible && modele.resultat?.reconnue != true {
                        Button("Passer cette phrase") { confirmerPassage = true }
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    Text("Ce pourcentage compare les mots reconnus à la phrase attendue. Il ne mesure pas directement les sons prononcés.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text("Votre enregistrement sert à cet essai puis est supprimé du serveur.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else if modele.erreur == nil {
                    ContentUnavailableView("Aucune phrase orale disponible", systemImage: "waveform")
                }
                if let erreur = modele.erreur {
                    MessageInterface(erreur).foregroundStyle(Color.rougeMintza)
                    if let diagnostic = modele.diagnosticMicrophone {
                        Text(verbatim: diagnostic).font(.caption.monospaced()).foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    if modele.exercices.isEmpty {
                        Button("Réessayer") { lancer { await modele.charger() } }.buttonStyle(.bordered)
                    }
                    if modele.microRefuse {
                        Button("Ouvrir les réglages") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        }.buttonStyle(.bordered)
                    }
                }
            }.padding(22).frame(maxWidth: 620).frame(maxWidth: .infinity)
        }.background(Color.fondMintza)
            .navigationTitle("Écouter puis répéter").navigationBarTitleDisplayMode(.inline)
            .task { if magasin.accesConnecte && !magasin.estApercu { await modele.charger() } }
            .onChange(of: modele.resultat) { _, resultat in
                if resultat != nil { Task { await magasin.synchroniser() } }
            }
            .onDisappear { action?.cancel(); modele.fermer() }
            .onChange(of: scene) { _, nouvelle in
                if nouvelle == .background || (nouvelle == .inactive && modele.phase != .autorisation) {
                    action?.cancel(); modele.interrompre()
                }
            }
            .onChange(of: magasin.accesConnecte) { _, connecte in
                if !connecte { action?.cancel(); modele.fermer(); fermer() }
            }
            .confirmationDialog("Passer cette phrase sans validation ?", isPresented: $confirmerPassage, titleVisibility: .visible) {
                Button("Passer cette phrase") { modele.suivante() }
            }
    }

    private func lancer(_ travail: @escaping @MainActor () async -> Void) {
        action?.cancel()
        action = Task { await travail() }
    }

    private var bilan: some View {
        VStack(spacing: 22) {
            Image(systemName: "waveform.circle.fill").font(.system(size: 70)).foregroundStyle(Color.vertMintza)
            Text("Entraînement oral terminé").font(.title.bold())
            Text("\(modele.reconnues.count) / \(modele.exercices.count) phrases reconnues").font(.headline)
            Text("Vous pouvez revenir vous entraîner à votre rythme.").multilineTextAlignment(.center)
            Text("Ce pourcentage compare les mots reconnus à la phrase attendue. Il ne mesure pas directement les sons prononcés.")
                .font(.footnote).foregroundStyle(.secondary)
            Button("Retour à la leçon") { fermer() }.buttonStyle(StyleBoutonCapsulePrincipal())
        }.frame(maxWidth: .infinity).padding(.vertical, 28)
    }
}
