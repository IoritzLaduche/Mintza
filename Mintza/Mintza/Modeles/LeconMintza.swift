import Foundation

struct MotMintza: Identifiable {
    var id: String { basque }
    let basque: String
    let francais: String
}

struct QuestionMintza {
    let enonce: String
    let choix: [String]
    let reponse: Int
    let explication: String
}

struct LeconMintza: Identifiable {
    let id: String
    let titre: String
    let icone: String
    let description: String
    let mots: [MotMintza]
    let questions: [QuestionMintza]

    static let toutes: [LeconMintza] = [
        LeconMintza(id: "salutations", titre: "Les salutations", icone: "hand.wave.fill", description: "Les premiers mots pour ouvrir la conversation.", mots: [
            MotMintza(basque: "Kaixo", francais: "Bonjour"), MotMintza(basque: "Agur", francais: "Au revoir"), MotMintza(basque: "Eskerrik asko", francais: "Merci"), MotMintza(basque: "Mesedez", francais: "S’il vous plaît"), MotMintza(basque: "Egun on", francais: "Bonjour (le matin)")
        ], questions: [
            QuestionMintza(enonce: "Comment saluer quelqu’un ?", choix: ["Agur", "Kaixo", "Ez"], reponse: 1, explication: "Kaixo signifie bonjour."),
            QuestionMintza(enonce: "Que signifie « Eskerrik asko » ?", choix: ["Merci", "Au revoir", "Bonjour"], reponse: 0, explication: "Eskerrik asko permet de remercier."),
            QuestionMintza(enonce: "Vous quittez un commerce. Que dites-vous ?", choix: ["Bai", "Egun on", "Agur"], reponse: 2, explication: "Agur signifie au revoir."),
            QuestionMintza(enonce: "Comment dire « S’il vous plaît » ?", choix: ["Mesedez", "Agur", "Kaixo"], reponse: 0, explication: "Mesedez accompagne une demande polie."),
            QuestionMintza(enonce: "Quelle salutation utilise-t-on le matin ?", choix: ["Gabon", "Egun on", "Arratsalde on"], reponse: 1, explication: "Egun on s’utilise le matin ; arratsalde on l’après-midi.")
        ]),
        LeconMintza(id: "presentation", titre: "Se présenter", icone: "person.fill", description: "Dites votre nom et faites connaissance.", mots: [
            MotMintza(basque: "Ni … naiz", francais: "Je suis …"), MotMintza(basque: "Zer moduz?", francais: "Comment ça va ?"), MotMintza(basque: "Ongi", francais: "Bien"), MotMintza(basque: "Bai", francais: "Oui"), MotMintza(basque: "Ez", francais: "Non")
        ], questions: [
            QuestionMintza(enonce: "Comment dire « Je suis Ane » ?", choix: ["Agur Ane", "Ni Ane naiz", "Ez Ane"], reponse: 1, explication: "Ni … naiz permet de se présenter."),
            QuestionMintza(enonce: "Que signifie « Zer moduz? » ?", choix: ["Comment ça va ?", "Combien ?", "Au revoir"], reponse: 0, explication: "Zer moduz? demande comment va votre interlocuteur."),
            QuestionMintza(enonce: "Comment répondre « Bien » ?", choix: ["Ez", "Mesedez", "Ongi"], reponse: 2, explication: "Ongi signifie bien."),
            QuestionMintza(enonce: "Que signifie « Bai » ?", choix: ["Non", "Oui", "Merci"], reponse: 1, explication: "Bai signifie oui."),
            QuestionMintza(enonce: "Comment dire « Non » ?", choix: ["Ez", "Bai", "Ongi"], reponse: 0, explication: "Ez signifie non.")
        ]),
        LeconMintza(id: "cafe", titre: "Au café", icone: "cup.and.saucer.fill", description: "Préparez votre première commande en euskara.", mots: [
            MotMintza(basque: "Kafe bat, mesedez", francais: "Un café, s’il vous plaît"), MotMintza(basque: "Ura", francais: "L’eau"), MotMintza(basque: "Esnea", francais: "Le lait"), MotMintza(basque: "Zenbat da?", francais: "Combien ça coûte ?"), MotMintza(basque: "Kontua, mesedez", francais: "L’addition, s’il vous plaît")
        ], questions: [
            QuestionMintza(enonce: "Comment commander un café ?", choix: ["Agur", "Kafe bat, mesedez", "Zer moduz?"], reponse: 1, explication: "Kafe bat, mesedez : un café, s’il vous plaît."),
            QuestionMintza(enonce: "Que signifie « Ura » ?", choix: ["Le lait", "Le café", "L’eau"], reponse: 2, explication: "Ura signifie l’eau."),
            QuestionMintza(enonce: "Comment demander le prix ?", choix: ["Zenbat da?", "Egun on", "Ni Ane naiz"], reponse: 0, explication: "Zenbat da? signifie combien ça coûte ?"),
            QuestionMintza(enonce: "Que signifie « Esnea » ?", choix: ["L’eau", "Le lait", "Le pain"], reponse: 1, explication: "Esnea signifie le lait."),
            QuestionMintza(enonce: "Comment demander l’addition ?", choix: ["Ongi", "Kaixo", "Kontua, mesedez"], reponse: 2, explication: "Kontua, mesedez : l’addition, s’il vous plaît.")
        ])
    ]
}
