import Foundation
import AVFoundation
import Combine
import UIKit

@MainActor
final class AudioRepetition: AudioRepetitionService {
    var interruption: (() -> Void)?
    private var lecteur: AVAudioPlayer?
    private var enregistreur: AVAudioRecorder?
    private var fichier: URL?
    private var generation = 0
    private var observateur: AnyCancellable?

    init() {
        observateur = NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .sink { [weak self] notification in
                guard let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      type == AVAudioSession.InterruptionType.began.rawValue else { return }
                Task { @MainActor [weak self] in self?.interruption?() }
            }
    }

    func demanderAutorisation() async -> Bool {
        let autorise = await AVAudioApplication.requestRecordPermission()
        // La réponse peut arriver avant la fermeture du dialogue système.
        if autorise {
            for _ in 0..<40 {
                if UIApplication.shared.applicationState == .active || Task.isCancelled { break }
                do { try await Task.sleep(for: .milliseconds(50)) } catch { break }
            }
        }
        return autorise
    }

    private func activerLecture() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
    }

    private func preparerMicrophone() throws -> Double {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setActive(false, options: .notifyOthersOnDeactivation)
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            // Une préférence matérielle, pas une fréquence imposée à l’encodeur.
            try? session.setPreferredSampleRate(44100)
            try session.setActive(true)
        } catch {
            throw ErreurDemarrageMicrophone(message: "La session audio ne peut pas être activée. Réessayez après avoir fermé les autres applications audio.",
                                            diagnostic: codeAudio(error, etape: "session"))
        }
        guard session.isInputAvailable, !session.currentRoute.inputs.isEmpty else {
            throw ErreurDemarrageMicrophone(message: "Aucun microphone disponible. Vérifiez l’entrée audio de l’appareil.",
                                            diagnostic: "audio:entree-absente")
        }
        let frequence = session.sampleRate
        // Mono 16 bits, au plus 48 kHz : moins de 1,5 Mo pour 15 secondes.
        return frequence.isFinite && (8000...48000).contains(frequence) ? frequence : 44100
    }

    private func codeAudio(_ erreur: Error, etape: String) -> String {
        let e = erreur as NSError
        return "audio:\(etape) · \(e.domain) · \(e.code)"
    }

    func lireReference(_ url: URL) async throws {
        let version = generation
        let (data, response) = try await URLSession.shared.data(from: url)
        try Task.checkCancellation()
        guard version == generation else { throw CancellationError() }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              !data.isEmpty, data.count < 2 * 1024 * 1024 else {
            throw ErreurMintza("L’audio de référence est indisponible.")
        }
        try await jouer(data)
    }

    func lireEnregistrement(_ audio: Data) async throws { try await jouer(audio) }

    private func jouer(_ data: Data) async throws {
        try Task.checkCancellation()
        try activerLecture()
        let player = try AVAudioPlayer(data: data)
        lecteur = player
        defer { player.stop(); if lecteur === player { lecteur = nil } }
        guard player.prepareToPlay(), player.play() else { throw ErreurMintza("Impossible de lire cet audio.") }
        while player.isPlaying { try await Task.sleep(for: .milliseconds(80)) }
        try Task.checkCancellation()
    }

    func commencer(dureeMax: Int) throws {
        lecteur?.stop(); lecteur = nil
        enregistreur?.stop(); enregistreur = nil
        if let fichier { try? FileManager.default.removeItem(at: fichier) }
        fichier = nil
        do {
            guard (1...15).contains(dureeMax) else {
                throw ErreurDemarrageMicrophone(message: "Impossible de démarrer le microphone.", diagnostic: "audio:duree-invalide")
            }
            let frequence = try preparerMicrophone()
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("mintza-repetition-\(UUID().uuidString).wav")
            fichier = url
            let recorder = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: frequence,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
            ])
            enregistreur = recorder
            guard recorder.prepareToRecord() else {
                throw ErreurDemarrageMicrophone(message: "Impossible de préparer l’enregistrement audio. Réessayez.",
                                                diagnostic: "audio:preparation-refusee")
            }
            guard recorder.record(forDuration: Double(dureeMax)) else {
                throw ErreurDemarrageMicrophone(message: "Impossible de démarrer le microphone.", diagnostic: "audio:demarrage-refuse")
            }
        } catch {
            annuler()
            if let e = error as? ErreurDemarrageMicrophone { throw e }
            throw ErreurDemarrageMicrophone(message: "Impossible de créer l’enregistrement audio. Réessayez.",
                                            diagnostic: codeAudio(error, etape: "fichier"))
        }
    }

    func arreter() throws -> Data {
        guard let recorder = enregistreur, let url = fichier else { throw ErreurMintza("Aucun enregistrement disponible.") }
        recorder.stop(); enregistreur = nil
        defer { try? FileManager.default.removeItem(at: url); fichier = nil }
        let data = try Data(contentsOf: url)
        guard !data.isEmpty else { throw ErreurMintza("Aucun enregistrement disponible.") }
        return data
    }

    func annuler() {
        generation += 1
        lecteur?.stop(); lecteur = nil
        enregistreur?.stop(); enregistreur = nil
        if let fichier { try? FileManager.default.removeItem(at: fichier) }
        fichier = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
