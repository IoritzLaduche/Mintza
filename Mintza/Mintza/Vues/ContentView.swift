import SwiftUI

private enum OngletMintza: Int, CaseIterable {
    case accueil, apprendre, carte, profil
    var titre: String {
        switch self { case .accueil: "Accueil"; case .apprendre: "Apprendre"; case .carte: "Carte"; case .profil: "Profil" }
    }
    var icone: String {
        switch self { case .accueil: "house"; case .apprendre: "book"; case .carte: "mappin.circle"; case .profil: "person.crop.circle" }
    }
}

struct ContentView: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("langueAppli") private var langueAppli = "fr"
    @StateObject private var magasin: SessionViewModel
    @StateObject private var catalogue: CatalogueViewModel
    @State private var onglet: OngletMintza = .accueil

    @State private var ongletsVisites: Set<OngletMintza> = [.accueil]
    private let estApercu: Bool

    init(apercu: Bool = false) {
        let estApercu = apercu || ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        self.estApercu = estApercu
        _magasin = StateObject(wrappedValue: estApercu
            ? SessionViewModel(coffre: CoffreIdentifiantsApercu(), depot: DepotEtatApercu(), apercu: true)
            : SessionViewModel())
        _catalogue = StateObject(wrappedValue: estApercu
            ? CatalogueViewModel(service: CatalogueApercu())
            : CatalogueViewModel())
    }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $onglet) {
                NavigationStack { VueAccueil() }
                    .tag(OngletMintza.accueil).toolbar(.hidden, for: .tabBar)
                NavigationStack {
                    if magasin.accesConnecte {
                        if ongletsVisites.contains(.apprendre) { VueApprentissageDistant(racine: true) }
                    }
                    else {
                        VueAccesReserve(titre: "Apprendre", icone: "book.closed",
                            explication: "Connectez-vous pour découvrir les leçons et enregistrer vos progrès.")
                    }
                }.tag(OngletMintza.apprendre).toolbar(.hidden, for: .tabBar)
                NavigationStack {
                    if magasin.accesConnecte {
                        if ongletsVisites.contains(.carte) { VueCarte(racine: true) }
                    }
                    else {
                        VueAccesReserve(titre: "Carte", icone: "map",
                            explication: "Connectez-vous pour découvrir les lieux où pratiquer le basque.")
                    }
                }.tag(OngletMintza.carte).toolbar(.hidden, for: .tabBar)
                NavigationStack {
                    if magasin.accesConnecte {
                        if ongletsVisites.contains(.profil) { VueProfil(racine: true) }
                    }
                    else {
                        VueAccesReserve(titre: "Profil", icone: "person.crop.circle",
                            explication: "Connectez-vous pour retrouver votre profil, vos favoris et votre progression.")
                    }
                }.tag(OngletMintza.profil).toolbar(.hidden, for: .tabBar)
            }
            // Fermer les anciennes piles de navigation lorsqu'un compte change.
            .id(magasin.profil?.id)
            barreOnglets
        }
        .tint(.vertMintza)
        .foregroundStyle(Color.encreMintza)
        .environmentObject(magasin)
        .environmentObject(catalogue)
        .task { if !estApercu { await magasin.restaurerSessionDistante() } }
        .task(id: magasin.accesConnecte) {
            if magasin.accesConnecte { await catalogue.charger() }
        }
        .task(id: "\(phase == .active)-\(magasin.profil?.id.uuidString ?? "")") {
            guard phase == .active, !estApercu, magasin.accesConnecte else { return }
            while !Task.isCancelled {
                await magasin.synchroniser()
                do { try await Task.sleep(for: .seconds(15)) } catch { return }
            }
        }
        .onChange(of: onglet) { _, selection in ongletsVisites.insert(selection) }
        .onChange(of: magasin.profil?.id) { _, _ in
            onglet = .accueil
            ongletsVisites = [.accueil]
        }
        .onChange(of: phase) { _, nouvellePhase in
            if nouvellePhase == .active && !estApercu { Task { await magasin.restaurerSessionDistante() } }
        }
        .environment(\.locale, Locale(identifier: langueAppli))
        .fullScreenCover(item: Binding<ProfilMintza?>(get: {
            guard magasin.accesConnecte, magasin.profil?.doitFairePositionnement == true else { return nil }
            return magasin.profil
        }, set: { _ in })) { profil in
            NavigationStack { VuePositionnement(profilID: profil.id) }
                .id(profil.id)
                .environmentObject(magasin)
                .environment(\.locale, Locale(identifier: langueAppli))
                .tint(.vertMintza)
                .foregroundStyle(Color.encreMintza)
        }
        .alert("Stockage local", isPresented: Binding(get: { magasin.erreurStockage != nil }, set: { if !$0 { magasin.erreurStockage = nil } })) {
            Button("Fermer", role: .cancel) { magasin.erreurStockage = nil }
        } message: { MessageInterface(magasin.erreurStockage ?? "") }
    }

    private var barreOnglets: some View {
        HStack(spacing: 0) {
            ForEach(OngletMintza.allCases, id: \.rawValue) { item in
                Button { onglet = item } label: {
                    VStack(spacing: 5) {
                        Image(systemName: item.icone + (onglet == item ? ".fill" : "")).font(.system(size: 22, weight: .regular))
                        Text(LocalizedStringKey(item.titre)).font(.caption2.weight(onglet == item ? .semibold : .regular))
                    }.frame(maxWidth: .infinity).frame(minHeight: 55)
                        .foregroundStyle(onglet == item ? Color.vertMintza : Color.secondary)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(onglet == item ? .isSelected : [])
                    .accessibilityIdentifier("onglet-\(item.rawValue)")
            }
        }.padding(.horizontal, 12).padding(.top, 5)
            .background(Color.surfaceMintza.ignoresSafeArea(edges: .bottom))
            .overlay(alignment: .top) { Color.traitMintza.frame(height: 0.5) }
    }
}

/// Les onglets restent consultables, mais leur contenu nécessite un compte connecté.
private struct VueAccesReserve: View {
    let titre: String
    let icone: String
    let explication: String
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VueEnTete()
                TitreMintza(titre: titre)
                VStack(spacing: 18) {
                    Image(systemName: icone).font(.system(size: 42, weight: .medium))
                        .foregroundStyle(Color.vertMintza).frame(width: 104, height: 104)
                        .background(Color.vertDouxMintza, in: RoundedRectangle(cornerRadius: 30))
                        .accessibilityHidden(true)
                    Text("Vous devez vous connecter")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .multilineTextAlignment(.center)
                    Text(LocalizedStringKey(explication)).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    NavigationLink(destination: VueConnexion()) {
                        Text("Se connecter").frame(maxWidth: .infinity)
                    }.buttonStyle(StyleBoutonCapsulePrincipal())
                    NavigationLink(destination: VueInscription()) {
                        Text("Créer mon compte").font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    }
                }.padding(.vertical, 28).frame(maxWidth: .infinity)
            }.padding(22).frame(maxWidth: 480).frame(maxWidth: .infinity)
        }.background(Color.fondMintza).toolbar(.hidden, for: .navigationBar)
    }
}
