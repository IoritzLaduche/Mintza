import Foundation

/// Le parcours d'exercices dépend de cette capacité, sans connaître la session ou le stockage.
@MainActor
protocol EnregistrementProgression {
    func terminer(_ lecon: LeconMintza, score: Int) throws
    func terminer(_ lecon: LeconDistante, score: Int, total: Int) throws
}
