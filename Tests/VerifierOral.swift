import Foundation

@MainActor
private final class AudioOralMemoire: AudioRepetitionService {
    var interruption: (() -> Void)?
    var autorise = true
    var echecDemarrage: Error?
    var appelsEnregistrement = 0
    var appelsAnnulation = 0
    var permissionSuspendue = false
    var permission: CheckedContinuation<Bool, Never>?
    func demanderAutorisation() async -> Bool {
        if permissionSuspendue { return await withCheckedContinuation { permission = $0 } }
        return autorise
    }
    func lireReference(_ url: URL) async throws {}
    func lireEnregistrement(_ audio: Data) async throws {}
    func commencer(dureeMax: Int) throws {
        appelsEnregistrement += 1
        if let echecDemarrage { throw echecDemarrage }
    }
    func arreter() throws -> Data { Data([1, 2, 3]) }
    func annuler() { appelsAnnulation += 1 }
}

@MainActor
private final class ServiceOralMemoire: RepetitionOraleService {
    let adresseAPI = URL(string: "https://mintza.example/api/index.php")!
    var liste: [ExerciceRepetitionOrale] = []
    var echec = false
    var reconnue = false
    var suspendre = false
    var attente: CheckedContinuation<ResultatRepetitionOrale, Error>?
    var appels = 0
    func exercices(idLecon: Int) async throws -> [ExerciceRepetitionOrale] { liste }
    func transcrire(_ audio: Data, exercice: ExerciceRepetitionOrale) async throws -> ResultatRepetitionOrale {
        appels += 1
        if echec { throw ErreurMintza("Le service vocal est momentanément indisponible.") }
        if suspendre { return try await withCheckedThrowingContinuation { attente = $0 } }
        return ResultatRepetitionOrale(transcription: reconnue ? exercice.phrase : "beste hitz bat", reconnue: reconnue, dureeTraitement: 1)
    }
}

@MainActor
func verifierParcoursOral() async throws -> Int {
    var compte = 0
    func v(_ condition: Bool, _ texte: String) {
        precondition(condition, texte); compte += 1
    }
    let objet: [String: Any] = [
        "idExo": 8001, "idLecon": 1001, "cleContenu": "mintza-oral-a1-saluer-01",
        "niveau": "A1", "phrase": "Kaixo, egun on.", "traduction": "Bonjour.",
        "consigneFR": "Écoute puis répète.", "consigneEU": "Entzun eta errepikatu.",
        "audioURL": "audio/references/mintza-oral-a1-saluer-01.mp3", "dureeMaxSecondes": 15,
    ]
    func decoder(_ valeur: [String: Any]) throws -> ExerciceRepetitionOrale {
        try JSONDecoder().decode(ExerciceRepetitionOrale.self, from: JSONSerialization.data(withJSONObject: valeur))
    }
    func resultatDecode(_ valeur: [String: Any]) throws -> ResultatRepetitionOrale {
        try JSONDecoder().decode(ResultatRepetitionOrale.self, from: JSONSerialization.data(withJSONObject: valeur))
    }
    var reponse: [String: Any] = ["transcription": "kafe mesedez", "reconnue": false, "dureeTraitement": 1.2]
    v(try resultatDecode(reponse).evaluation == nil, "Ancien serveur sans score encore décodable")
    let note: [String: Int] = ["pourcentage": 67, "substitutions": 0, "omissions": 1, "ajouts": 0, "motsAttendus": 3]
    reponse["evaluation"] = note
    let retour = try resultatDecode(reponse)
    v(retour.evaluation?.pourcentage == 67 && retour.evaluation?.omissions == 1 && !retour.reconnue,
      "Score partiel et différences décodés sans valider une correspondance exacte")
    for (cle, valeur) in [("pourcentage", -1), ("pourcentage", 101), ("omissions", -1), ("motsAttendus", 0)] {
        var invalide = note; invalide[cle] = valeur; reponse["evaluation"] = invalide
        do { _ = try resultatDecode(reponse); preconditionFailure("Score incohérent accepté") }
        catch { compte += 1 }
    }
    let exercice = try decoder(objet)
    v(try exercice.adresseAudio(depuis: URL(string: "https://mintza.example/api/index.php")!).absoluteString
      == "https://mintza.example/api/audio/references/mintza-oral-a1-saluer-01.mp3", "URL audio relative résolue sur la même API HTTPS")
    for changement in [
        ["niveau": "B2"], ["audioURL": "https://autre.example/audio.mp3"],
        ["audioURL": "http://mintza.example/audio.mp3"], ["audioURL": "audio/references/../secret"],
        ["audioURL": "audio/references/a.mp3?cle=1"],
    ] {
        var o = objet
        for (k, val) in changement { o[k] = val }
        do {
            _ = try decoder(o).adresseAudio(depuis: URL(string: "https://mintza.example/api/index.php")!)
            preconditionFailure("Contrat oral invalide accepté")
        } catch { compte += 1 }
    }
    let service = ServiceOralMemoire(); service.liste = [exercice, exercice]
    let audio = AudioOralMemoire()
    let vm = RepetitionOraleViewModel(idLecon: 1001, service: service, audio: audio)
    await vm.charger()
    await vm.commencerEnregistrement()
    v(audio.appelsEnregistrement == 0, "Écoute préalable obligatoire")
    await vm.ecouterReference()
    v(vm.referenceEcoutee && vm.peutEnregistrer, "Écoute de référence débloque le microphone")
    audio.autorise = false
    await vm.commencerEnregistrement()
    v(vm.microRefuse && audio.appelsEnregistrement == 0, "Permission refusée : pas de capture")
    audio.autorise = true
    await vm.commencerEnregistrement()
    v(vm.phase == .enregistrement && audio.appelsEnregistrement == 1, "Démarrage explicite de la capture")
    vm.arreterEnregistrement()
    v(vm.peutEnvoyer && vm.enregistrement != nil, "Arrêt permet la réécoute et l’envoi")
    await vm.reecouter()
    v(vm.peutEnvoyer, "Réécouter ne perd pas l’enregistrement")
    service.echec = true
    await vm.envoyer()
    v(vm.erreur != nil && vm.enregistrement != nil && vm.peutEnvoyer, "Échec réseau réessayable sans réenregistrement")
    service.echec = false
    await vm.envoyer()
    v(vm.resultat?.reconnue == false && vm.reconnues.isEmpty, "Échec ASR ne valide pas la phrase")
    await vm.commencerEnregistrement()
    vm.arreterEnregistrement(); service.reconnue = true
    await vm.envoyer()
    v(vm.resultat?.reconnue == true && vm.reconnues.count == 1, "Phrase reconnue conservée dans le bilan de séance")
    let avant = service.appels
    await vm.envoyer()
    v(service.appels == avant, "Pas de double envoi après correction")
    vm.suivante()
    v(vm.index == 1 && !vm.referenceEcoutee && vm.enregistrement == nil && vm.resultat == nil, "Phrase suivante : état et données audio réinitialisés")
    vm.suivante()
    v(vm.phase == .terminee && vm.reconnues.count == 1, "Passer une phrase ne la valide pas artificiellement")

    let serviceEchec = ServiceOralMemoire(); serviceEchec.liste = [exercice]
    let audioEchec = AudioOralMemoire()
    let vmEchec = RepetitionOraleViewModel(idLecon: 1001, service: serviceEchec, audio: audioEchec)
    await vmEchec.charger(); await vmEchec.ecouterReference()
    let messageMicro = "Aucun microphone disponible. Vérifiez l’entrée audio de l’appareil."
    audioEchec.echecDemarrage = ErreurDemarrageMicrophone(message: messageMicro, diagnostic: "audio:entree-absente")
    await vmEchec.commencerEnregistrement()
    v(vmEchec.erreur == messageMicro && vmEchec.diagnosticMicrophone == "audio:entree-absente",
      "Une permission accordée ne masque pas une entrée audio indisponible")
    v(vmEchec.phase == .prete && vmEchec.enregistrement == nil && audioEchec.appelsAnnulation == 1,
      "Échec de démarrage : nettoyage du matériel et nouvel essai possible")
    audioEchec.echecDemarrage = NSError(domain: "NSOSStatusErrorDomain", code: -50)
    await vmEchec.commencerEnregistrement()
    v(vmEchec.diagnosticMicrophone?.contains("-50") == true && !vmEchec.microRefuse,
      "Code système conservé sans confondre configuration et autorisation")
    audioEchec.echecDemarrage = nil
    await vmEchec.commencerEnregistrement()
    v(vmEchec.phase == .enregistrement && vmEchec.diagnosticMicrophone == nil && vmEchec.erreur == nil,
      "Nouvel essai réussi après une erreur matérielle")
    vmEchec.fermer()
    v(vmEchec.diagnosticMicrophone == nil && vmEchec.enregistrement == nil,
      "Fermeture : aucun diagnostic ni fichier conservé")

    let service2 = ServiceOralMemoire(); service2.liste = [exercice]
    let audio2 = AudioOralMemoire()
    let interrompu = RepetitionOraleViewModel(idLecon: 1001, service: service2, audio: audio2)
    await interrompu.charger(); await interrompu.ecouterReference()
    audio2.permissionSuspendue = true
    let permission = Task { await interrompu.commencerEnregistrement() }
    while audio2.permission == nil { await Task.yield() }
    interrompu.interrompre()
    audio2.permission?.resume(returning: true); await permission.value
    v(audio2.appelsEnregistrement == 0 && !interrompu.referenceEcoutee, "Fermeture pendant la permission : aucune capture tardive")
    audio2.permissionSuspendue = false
    await interrompu.ecouterReference(); await interrompu.commencerEnregistrement()
    audio2.interruption?()
    v(interrompu.phase == .prete && interrompu.enregistrement == nil, "Interruption audio : arrêt et suppression des données")
    await interrompu.ecouterReference(); await interrompu.commencerEnregistrement()
    interrompu.arreterEnregistrement()
    service2.suspendre = true
    let envoi = Task { await interrompu.envoyer() }
    while service2.attente == nil { await Task.yield() }
    interrompu.fermer()
    service2.attente?.resume(returning: ResultatRepetitionOrale(transcription: exercice.phrase, reconnue: true, dureeTraitement: 1))
    await envoi.value
    v(interrompu.resultat == nil && interrompu.reconnues.isEmpty && interrompu.enregistrement == nil, "Réponse réseau après fermeture ignorée")
    var court = objet; court["dureeMaxSecondes"] = 1
    let serviceCourt = ServiceOralMemoire(); serviceCourt.liste = [try decoder(court)]
    let audioCourt = AudioOralMemoire()
    let vmCourt = RepetitionOraleViewModel(idLecon: 1001, service: serviceCourt, audio: audioCourt)
    await vmCourt.charger(); await vmCourt.ecouterReference(); await vmCourt.commencerEnregistrement()
    try await Task.sleep(for: .milliseconds(1200))
    v(vmCourt.phase == .prete && vmCourt.enregistrement != nil, "Arrêt automatique à la durée maximale")
    vmCourt.fermer()
    print("\(compte) contrôles du parcours oral réussis.")
    return compte
}
