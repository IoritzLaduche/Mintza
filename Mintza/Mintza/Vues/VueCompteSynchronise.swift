import SwiftUI

struct VueSynchronisationCompte: View {
    @EnvironmentObject private var magasin: SessionViewModel
    @State private var confirmer = false
    @State private var confirmerAbandon = false
    @State private var erreur: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Compte synchronisé", systemImage: "arrow.triangle.2.circlepath").font(.headline)
            if magasin.synchronisationEnCours { ProgressView("Synchronisation…") }
            else if magasin.nombreModificationsEnAttente > 0 {
                Text("Modifications en attente : \(magasin.nombreModificationsEnAttente)").font(.subheadline)
            } else { Text("Vos progrès sont enregistrés sur le serveur.").font(.subheadline).foregroundStyle(.secondary) }
            if let erreur = magasin.erreurSynchronisation { MessageInterface(erreur).font(.footnote).foregroundStyle(Color.rougeMintza) }
            Button("Synchroniser maintenant") { Task { await magasin.synchroniser() } }.disabled(magasin.synchronisationEnCours)
            if magasin.profil?.refusSynchronisation?.contains(where: { $0.statut == 409 }) == true {
                Button("Renvoyer mes modifications") { confirmer = true }
            }
            if magasin.nombreConflits > 0 {
                Button("Écarter les envois refusés", role: .destructive) { confirmerAbandon = true }
            }
        }.frame(maxWidth: .infinity, alignment: .leading).carteMintza()
            .confirmationDialog("Remplacer les informations du serveur par vos modifications en attente ?", isPresented: $confirmer, titleVisibility: .visible) {
                Button("Renvoyer mes modifications") {
                    do { try magasin.renvoyerModificationsRefusees() } catch { erreur = error.localizedDescription }
                }
            }
            .confirmationDialog("Retirer les envois refusés ? Les progrès déjà synchronisés seront conservés.", isPresented: $confirmerAbandon, titleVisibility: .visible) {
                Button("Écarter les envois refusés", role: .destructive) {
                    do { try magasin.ecarterModificationsRefusees() } catch { erreur = error.localizedDescription }
                }
            }.erreurMintza($erreur)
    }
}

struct VueMethodesConnexion: View {
    @EnvironmentObject private var magasin: SessionViewModel
    @State private var ancien = ""
    @State private var nouveau = ""
    @State private var confirmation = ""
    @State private var enCours = false
    @State private var erreur: String?
    @State private var succes = false
    var body: some View {
        Form {
            Section("Compte Mintza") {
                Text(verbatim: magasin.profil?.email ?? "")
                Text("Les deux méthodes donnent accès au même compte et aux mêmes progrès.").font(.footnote)
            }
            Section("Connexion Google") {
                if magasin.profil?.googleLie == true { Label("Google est associé à ce compte", systemImage: "checkmark.circle") }
                else {
                    Text("Choisissez le compte Google portant la même adresse e-mail.").font(.footnote)
                    Button("Associer Google à mon compte") {
                        enCours = true
                        Task {
                            defer { enCours = false }
                            do { try await magasin.associerGoogle() }
                            catch { if !ServiceConnexionGoogle.estAnnulation(error) { erreur = error.localizedDescription } }
                        }
                    }
                }
            }
            Section("Connexion par mot de passe") {
                if magasin.profil?.aMotDePasse == true {
                    SecureField("Mot de passe actuel", text: $ancien).textContentType(.password)
                }
                SecureField("Nouveau mot de passe", text: $nouveau).textContentType(.newPassword)
                SecureField("Confirmer le mot de passe", text: $confirmation).textContentType(.newPassword)
                Button("Enregistrer le mot de passe") {
                    enCours = true; succes = false
                    Task {
                        defer { enCours = false }
                        do { try await magasin.changerMotDePasse(ancien: ancien, nouveau: nouveau); ancien = ""; nouveau = ""; confirmation = ""; succes = true }
                        catch { erreur = error.localizedDescription }
                    }
                }.disabled(nouveau.count < 8 || nouveau.utf8.count > 256 || nouveau != confirmation)
                if magasin.profil?.googleLie == true {
                    Button("Réinitialiser ce mot de passe avec Google") {
                        enCours = true; succes = false
                        Task {
                            defer { enCours = false }
                            do { try await magasin.changerMotDePasse(ancien: "", nouveau: nouveau, avecGoogle: true); ancien = ""; nouveau = ""; confirmation = ""; succes = true }
                            catch { if !ServiceConnexionGoogle.estAnnulation(error) { erreur = error.localizedDescription } }
                        }
                    }.disabled(nouveau.count < 8 || nouveau.utf8.count > 256 || nouveau != confirmation)
                }
                if succes { Text("Mot de passe enregistré. Les autres appareils devront se reconnecter.").foregroundStyle(Color.vertMintza) }
            }
            if enCours { ProgressView() }
        }.disabled(enCours).navigationTitle("Méthodes de connexion").erreurMintza($erreur)
    }
}
