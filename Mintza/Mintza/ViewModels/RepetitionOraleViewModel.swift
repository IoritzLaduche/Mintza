import Foundation
import Combine

@MainActor
final class RepetitionOraleViewModel: ObservableObject {
    @Published private(set) var exercices: [ExerciceRepetitionOrale] = []
    @Published private(set) var index = 0
    @Published private(set) var phase: PhaseRepetitionOrale = .chargement
    @Published private(set) var referenceEcoutee = false
    @Published private(set) var secondes = 0
    @Published private(set) var resultat: ResultatRepetitionOrale?
    @Published private(set) var erreur: String?
    @Published private(set) var microRefuse = false
    @Published private(set) var diagnosticMicrophone: String?
    @Published private(set) var reconnues: Set<Int> = []
    private(set) var enregistrement: Data?
    private let service: any RepetitionOraleService
    private let audio: any AudioRepetitionService
    private let idLecon: Int
    private var generation = 0
    private var minuterie: Task<Void, Never>?

    init(idLecon: Int, service: any RepetitionOraleService, audio: any AudioRepetitionService) {
        self.idLecon = idLecon; self.service = service; self.audio = audio
        audio.interruption = { [weak self] in self?.interrompre() }
    }
    var exercice: ExerciceRepetitionOrale? { exercices.indices.contains(index) ? exercices[index] : nil }
    var disponible: Bool { phase == .prete || phase == .resultat }
    var peutEnregistrer: Bool { disponible && referenceEcoutee }
    var peutEnvoyer: Bool { phase == .prete && enregistrement != nil }

    func charger() async {
        let version = generation
        phase = .chargement; erreur = nil
        do {
            let liste = try await service.exercices(idLecon: idLecon)
            try Task.checkCancellation()
            guard version == generation else { return }
            exercices = liste; phase = .prete
        } catch {
            guard version == generation else { return }
            phase = .prete
            if !(error is CancellationError) { erreur = error.localizedDescription }
        }
    }

    func ecouterReference() async {
        guard disponible, let exercice else { return }
        let version = generation
        phase = .ecoute; erreur = nil
        do {
            let url = try exercice.adresseAudio(depuis: service.adresseAPI)
            try await audio.lireReference(url)
            try Task.checkCancellation()
            guard version == generation else { return }
            referenceEcoutee = true
        } catch {
            if version == generation && !(error is CancellationError) { erreur = "L’audio de référence est indisponible." }
        }
        if version == generation { phase = resultat == nil ? .prete : .resultat }
    }

    func commencerEnregistrement() async {
        guard peutEnregistrer, let exercice else { return }
        let version = generation
        phase = .autorisation; erreur = nil; microRefuse = false; diagnosticMicrophone = nil
        let autorise = await audio.demanderAutorisation()
        guard version == generation, !Task.isCancelled else { return }
        guard autorise else {
            phase = resultat == nil ? .prete : .resultat
            microRefuse = true; erreur = "Autorisez le microphone dans les réglages pour répéter la phrase."
            return
        }
        do {
            try audio.commencer(dureeMax: exercice.dureeMaxSecondes)
            enregistrement = nil; resultat = nil; secondes = 0; phase = .enregistrement
            minuterie?.cancel()
            minuterie = Task { [weak self] in
                for _ in 0..<exercice.dureeMaxSecondes {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                    guard let self, self.phase == .enregistrement else { return }
                    self.secondes += 1
                }
                self?.arreterEnregistrement()
            }
        } catch {
            audio.annuler(); enregistrement = nil; resultat = nil
            phase = .prete
            if let e = error as? ErreurDemarrageMicrophone {
                erreur = e.message; diagnosticMicrophone = e.diagnostic
            } else {
                erreur = "Impossible de démarrer le microphone."
                let e = error as NSError
                diagnosticMicrophone = "audio:demarrage · \(e.domain) · \(e.code)"
            }
        }
    }

    func arreterEnregistrement() {
        guard phase == .enregistrement else { return }
        minuterie?.cancel(); minuterie = nil
        do { enregistrement = try audio.arreter(); erreur = nil }
        catch { enregistrement = nil; erreur = "Aucun enregistrement disponible." }
        phase = .prete
    }

    func reecouter() async {
        guard phase == .prete || phase == .resultat, let enregistrement else { return }
        let version = generation
        phase = .reecoute; erreur = nil
        do { try await audio.lireEnregistrement(enregistrement) }
        catch { if version == generation && !(error is CancellationError) { erreur = "Impossible de lire cet audio." } }
        if version == generation { phase = resultat == nil ? .prete : .resultat }
    }

    func envoyer() async {
        guard peutEnvoyer, let exercice, let enregistrement else { return }
        let version = generation
        phase = .envoi; erreur = nil
        do {
            let r = try await service.transcrire(enregistrement, exercice: exercice)
            try Task.checkCancellation()
            guard version == generation else { return }
            resultat = r; phase = .resultat
            if r.reconnue { reconnues.insert(exercice.id) }
        } catch {
            guard version == generation else { return }
            phase = .prete
            if !(error is CancellationError) { erreur = error.localizedDescription }
        }
    }

    func suivante() {
        guard disponible, exercice != nil else { return }
        nettoyer()
        if index + 1 < exercices.count { index += 1; phase = .prete }
        else { phase = .terminee }
    }

    private func nettoyer() {
        generation += 1; minuterie?.cancel(); minuterie = nil
        audio.annuler(); enregistrement = nil; resultat = nil
        referenceEcoutee = false; secondes = 0; erreur = nil; microRefuse = false; diagnosticMicrophone = nil
    }

    func interrompre() {
        guard phase != .terminee else { return }
        nettoyer(); phase = .prete
        erreur = "L’exercice oral a été interrompu. Écoutez à nouveau la phrase."
    }
    func fermer() { nettoyer(); if phase != .terminee { phase = .prete } }
}
