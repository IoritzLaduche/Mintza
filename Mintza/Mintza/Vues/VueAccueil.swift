import SwiftUI
struct VueAccueil: View {
    @EnvironmentObject private var magasin: SessionViewModel
    @EnvironmentObject private var catalogue: CatalogueViewModel
    @StateObject private var modele = AccueilViewModel()
    private var prochaineLecon: LeconDistante? { modele.prochaineLecon(lecons: catalogue.lecons, profil: magasin.profil) }
    var body: some View {
        Group {
            if magasin.accesConnecte { accueilConnecte }
            else { accueilVisiteur }
        }
    }

    private var accueilConnecte: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VueEnTete().padding(.horizontal, 22)
                VStack(alignment: .leading, spacing: 6) {
                    Text(magasin.profil.map { LocalizedStringKey("Kaixo, \($0.prenom) !") } ?? LocalizedStringKey("Kaixo !"))
                        .font(.system(.largeTitle, design: .rounded, weight: .bold)).tracking(-0.8)
                    Text("Quelques mots aujourd’hui.\nUne conversation demain.")
                        .font(.body).lineSpacing(4)
                }.padding(.horizontal, 22)
                VStack(spacing: 0) {
                    IllustrationMintza(nom: "MintzaAccueil", hauteur: 270)
                    if let lecon = prochaineLecon {
                        NavigationLink { VueLeconDistante(lecon: lecon) } label: {
                            HStack { Text(LocalizedStringKey(magasin.nombreLeconsTerminees > 0 ? "Continuer ma leçon" : "Commencer à apprendre")); Spacer(); Image(systemName: "arrow.right") }
                        }.buttonStyle(StyleBoutonCapsulePrincipal())
                            .padding(5).background(Color.fondMintza, in: RoundedRectangle(cornerRadius: 22))
                            .padding(.horizontal, 18).padding(.top, -22)
                    }
                }
                VStack(spacing: 14) {
                    CarteObjectif()
                    HStack(spacing: 12) {
                        NavigationLink { VueApprentissageDistant() } label: {
                            CarteMenu(titre: "Apprendre", sousTitre: "Leçons courtes", icone: "book", couleur: .vertMintza)
                        }
                        NavigationLink { VueCarte() } label: {
                            CarteMenu(titre: "Pratiquer", sousTitre: "Dans les commerces", icone: "mappin.and.ellipse", couleur: .rougeMintza)
                        }
                    }.buttonStyle(.plain)
                    if magasin.peutGererCommerces {
                        NavigationLink { VueEspaceCommercant() } label: {
                            HStack { Label("Mon espace commerçant", systemImage: "storefront"); Spacer(); Image(systemName: "chevron.right") }.font(.subheadline.weight(.semibold)).carteMintza()
                        }.buttonStyle(.plain)
                    }
                    if magasin.estAdmin {
                        NavigationLink { VueAdministration() } label: {
                            HStack { Label("Administration", systemImage: "checkmark.shield"); Spacer(); Image(systemName: "chevron.right") }.font(.subheadline.weight(.semibold)).carteMintza()
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 22)
            }.padding(.top, 12).padding(.bottom, 20)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
        }.background(Color.fondMintza).toolbar(.hidden, for: .navigationBar)
    }

    private var accueilVisiteur: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VueEnTete()
                TitreMintza(titre: "Bienvenue sur Mintza", sousTitre: "Quelques mots aujourd’hui.\nUne conversation demain.")
                IllustrationMintza(nom: "MintzaAccueil", hauteur: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                VStack(alignment: .leading, spacing: 8) {
                    Text("Le basque, dans la vie de tous les jours")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                    Text("Mintza relie l’apprentissage du basque aux échanges du quotidien dans le Pays Basque. Apprenez quelques mots, puis osez les utiliser autour de vous.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Text("Connectez-vous pour accéder aux leçons, à la carte et à votre progression.")
                    .font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 12) {
                    NavigationLink(destination: VueConnexion()) {
                        Text("Se connecter").frame(maxWidth: .infinity)
                    }.buttonStyle(StyleBoutonCapsulePrincipal())
                    NavigationLink(destination: VueInscription()) {
                        Text("Créer mon compte").font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                            .background(Color.surfaceMintza, in: RoundedRectangle(cornerRadius: 17))
                            .overlay(RoundedRectangle(cornerRadius: 17).stroke(Color.traitMintza))
                    }.buttonStyle(.plain)
                }
                VStack(alignment: .leading, spacing: 16) {
                    Text("Comment fonctionne Mintza ?").font(.headline)
                    presentation(icone: "book", titre: "Apprendre à votre rythme",
                        detail: "Des leçons courtes pour préparer vos premiers échanges en basque.")
                    presentation(icone: "map", titre: "Pratiquer autour de vous",
                        detail: "Une carte pour découvrir les lieux et les commerces où échanger en basque.")
                    presentation(icone: "chart.line.uptrend.xyaxis", titre: "Voir vos progrès",
                        detail: "Retrouvez vos résultats, vos objectifs et vos favoris dans votre espace personnel.")
                }.carteMintza()
                Text("Un projet étudiant ISA NUM pour rapprocher l’apprentissage de l’euskara des échanges du quotidien dans le Pays Basque.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "lock.shield").foregroundStyle(Color.vertMintza).accessibilityHidden(true)
                    Text("Un compte est nécessaire pour utiliser Mintza.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(22).frame(maxWidth: 480).frame(maxWidth: .infinity)
        }.background(Color.fondMintza).toolbar(.hidden, for: .navigationBar)
    }

    private func presentation(icone: String, titre: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icone).font(.title3).foregroundStyle(Color.vertMintza)
                .frame(width: 32, height: 32).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(LocalizedStringKey(titre)).font(.subheadline.weight(.semibold))
                Text(LocalizedStringKey(detail)).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct CarteMenu: View {
    let titre: String
    let sousTitre: String
    let icone: String
    let couleur: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icone).font(.system(size: 26, weight: .medium)).foregroundStyle(couleur)
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
            }
            Text(LocalizedStringKey(titre)).font(.headline)
            Text(LocalizedStringKey(sousTitre)).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading).carteMintza()
    }
}
#Preview("Mintza") {
    ContentView(apercu: true)
}
