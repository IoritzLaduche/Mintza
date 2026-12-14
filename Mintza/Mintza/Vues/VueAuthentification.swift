import SwiftUI
import GoogleSignInSwift

private struct ChampAuthentification<Contenu: View>: View {
    let icone: String
    @ViewBuilder var contenu: () -> Contenu
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icone).foregroundStyle(Color.vertMintza).frame(width: 20).accessibilityHidden(true)
            contenu().frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 15).padding(.vertical, 12).frame(minHeight: 50)
        .background(Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.traitMintza, lineWidth: 1))
    }
}

private struct TitreAuthentification: View {
    let titre: LocalizedStringKey
    let sousTitre: LocalizedStringKey
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(titre).font(.system(.title2, design: .rounded, weight: .bold)).foregroundStyle(Color.encreMintza)
            Text(sousTitre).font(.subheadline).foregroundStyle(.secondary)
        }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct VueConnexion: View {
    @StateObject private var modele = ConnexionViewModel()
    var racine = false
    @EnvironmentObject private var magasin: SessionViewModel
    @Environment(\.colorScheme) private var apparence
    @FocusState private var champActif: Champ?
    private enum Champ { case email, motDePasse }

    var body: some View {
        Group {
            if magasin.accesConnecte { VueProfil(racine: racine) }
            else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VueEnTete()
                        TitreAuthentification(titre: "Votre espace Mintza", sousTitre: "Chaque échange vous fait avancer.")
                        boutonGoogle
                        HStack(spacing: 12) {
                            Rectangle().fill(Color.traitMintza).frame(height: 1)
                            Text("ou avec votre adresse e-mail").font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.center).layoutPriority(1)
                            Rectangle().fill(Color.traitMintza).frame(height: 1)
                        }.accessibilityElement(children: .combine)
                        VStack(spacing: 10) {
                            ChampAuthentification(icone: "envelope") {
                                TextField("Adresse e-mail", text: $modele.adresseEmail)
                                    .keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                                    .textContentType(.username).submitLabel(.next).focused($champActif, equals: .email)
                                    .accessibilityLabel("Adresse e-mail")
                            }
                            ChampAuthentification(icone: "lock") {
                                SecureField("Mot de passe", text: $modele.motDePasse).textContentType(.password)
                                    .submitLabel(.go).focused($champActif, equals: .motDePasse).accessibilityLabel("Mot de passe")
                            }
                        }.onSubmit {
                            if champActif == .email { champActif = .motDePasse }
                            else { champActif = nil; Task { await modele.connecter(magasin: magasin) } }
                        }
                        Button { champActif = nil; Task { await modele.connecter(magasin: magasin) } } label: { Text("Se connecter").frame(maxWidth: .infinity) }
                            .buttonStyle(StyleBoutonCapsulePrincipal()).disabled(!modele.formulaireValide)
                        ViewThatFits(in: .horizontal) {
                            HStack {
                                lienInscription
                                Spacer(minLength: 12)
                                lienRecuperation
                            }
                            VStack(spacing: 0) { lienInscription; lienRecuperation }.frame(maxWidth: .infinity)
                        }
                        Text("Votre compte et vos progrès sont synchronisés avec Mintza.").font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 22).padding(.vertical, 16)
                    .frame(maxWidth: 480).frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively).background(Color.fondMintza)
                .navigationTitle("Connexion").navigationBarTitleDisplayMode(.inline)
                .toolbar(racine ? .hidden : .visible, for: .navigationBar)
            }
        }.erreurMintza($modele.erreur).disabled(modele.connexionEnCours)
    }

    private var lienInscription: some View {
        NavigationLink(destination: VueInscription()) {
            Text("Créer mon compte").font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }
    }
    private var lienRecuperation: some View {
        NavigationLink(destination: VueRecuperationCompte()) {
            Text("Mot de passe oublié ?").font(.caption).foregroundStyle(.secondary).frame(minHeight: 44)
        }
    }
    private var boutonGoogle: some View {
        Button { champActif = nil; Task { await modele.connecterAvecGoogle(magasin: magasin) } } label: {
            HStack(spacing: 12) {
                GoogleSignInButton(scheme: apparence == .dark ? .dark : .light, style: .icon) { }
                    .frame(width: 36, height: 36).clipShape(Circle())
                    .allowsHitTesting(false).accessibilityHidden(true)
                Text("Continuer avec Google").font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
                if modele.connexionEnCours { ProgressView().tint(.vertMintza).accessibilityLabel("Connexion en cours…") }
                else { Image(systemName: "arrow.right").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).accessibilityHidden(true) }
            }
            .padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 56)
            .background(Color.surfaceMintza, in: Capsule())
            .overlay(Capsule().stroke(Color.vertMintza.opacity(0.22), lineWidth: 1))
            .shadow(color: Color.black.opacity(apparence == .dark ? 0 : 0.04), radius: 7, x: 0, y: 3)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain).disabled(modele.connexionEnCours || magasin.estApercu).accessibilityIdentifier("connexion-google")
    }

}

struct VueInscription: View {
    @StateObject private var modele = InscriptionViewModel()
    @EnvironmentObject private var magasin: SessionViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var tailleTexte
    @FocusState private var champActif: Champ?
    private enum Champ: CaseIterable { case prenom, nom, email, motDePasse, confirmation }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VueEnTete()
                TitreAuthentification(titre: "Créer mon compte", sousTitre: "Chaque échange vous fait avancer.")
                VStack(spacing: 10) {
                    let disposition = tailleTexte.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
                    disposition {
                        ChampAuthentification(icone: "person") {
                            TextField("Prénom", text: $modele.prenom).textContentType(.givenName).submitLabel(.next)
                                .focused($champActif, equals: .prenom).accessibilityLabel("Prénom")
                        }
                        ChampAuthentification(icone: "person") {
                            TextField("Nom", text: $modele.nom).textContentType(.familyName).submitLabel(.next)
                                .focused($champActif, equals: .nom).accessibilityLabel("Nom")
                        }
                    }
                    ChampAuthentification(icone: "envelope") {
                        TextField("Adresse e-mail", text: $modele.adresseEmail).keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never).autocorrectionDisabled().textContentType(.username)
                            .submitLabel(.next).focused($champActif, equals: .email).accessibilityLabel("Adresse e-mail")
                    }
                    ChampAuthentification(icone: "lock") {
                        SecureField("Mot de passe", text: $modele.motDePasse).textContentType(.newPassword)
                            .submitLabel(.next).focused($champActif, equals: .motDePasse).accessibilityLabel("Mot de passe")
                    }
                    ChampAuthentification(icone: "lock.badge.checkmark") {
                        SecureField("Confirmer le mot de passe", text: $modele.confirmationMotDePasse).textContentType(.newPassword)
                            .submitLabel(.done).focused($champActif, equals: .confirmation).accessibilityLabel("Confirmer le mot de passe")
                    }
                }
                .onSubmit {
                    guard let champActif, let index = Champ.allCases.firstIndex(of: champActif) else { return }
                    if index + 1 < Champ.allCases.count { self.champActif = Champ.allCases[index + 1] }
                    else if modele.formulaireValide { soumettre() }
                }
                if !modele.confirmationMotDePasse.isEmpty && modele.confirmationMotDePasse != modele.motDePasse {
                    Text("Les mots de passe ne correspondent pas.").font(.caption).foregroundStyle(Color.rougeMintza)
                } else {
                    Text("8 caractères minimum.").font(.caption).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Je suis").font(.subheadline.weight(.medium))
                    Picker("Je suis", selection: $modele.role) {
                        Text("Apprenant").tag(RoleMintza.apprenant)
                        Text("Commerçant").tag(RoleMintza.commercant)
                    }.pickerStyle(.segmented)
                }
                Button(action: soumettre) { Text("Créer mon compte").frame(maxWidth: .infinity) }
                    .buttonStyle(StyleBoutonCapsulePrincipal()).disabled(!modele.formulaireValide || modele.enCours)
                if modele.enCours { ProgressView("Connexion en cours…") }
                Text("Un seul compte Mintza pour retrouver vos progrès sur vos appareils.")
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 22).padding(.vertical, 12).frame(maxWidth: 480).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively).background(Color.fondMintza)
        .toolbar(.visible, for: .navigationBar).navigationTitle("S’inscrire").navigationBarTitleDisplayMode(.inline)
        .erreurMintza($modele.erreur)
    }

    private func soumettre() {
        champActif = nil
        Task { if await modele.inscrire(magasin: magasin) { dismiss() } }
    }
}

struct VueRecuperationCompte: View {
    var body: some View {
        Form {
            Section {
                Label("Compte local", systemImage: "lock.shield").font(.headline)
                Text("La récupération par e-mail n’est pas disponible : aucun service d’envoi n’est configuré.")
                Text("Si Google est associé à votre compte, connectez-vous avec Google puis changez votre mot de passe dans votre profil. Sinon, la récupération attend la configuration du service d’e-mail.")
                NavigationLink("Retour à la connexion", destination: VueConnexion())
            }
        }.fondFormulaireMintza().toolbar(.visible, for: .navigationBar).navigationTitle("Aide à la connexion").navigationBarTitleDisplayMode(.inline)
    }
}
