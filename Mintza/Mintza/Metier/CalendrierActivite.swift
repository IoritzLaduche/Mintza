import Foundation

final class CalendrierActivite {
    static func cleJour(_ date: Date = Date()) -> String {
        let format = DateFormatter()
        format.calendar = Calendar(identifier: .gregorian)
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd"
        return format.string(from: date)
    }

    static func semaine(date: Date = Date(), calendrier: Calendar = .current) -> [Date] {
        let debut = calendrier.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        return (0..<7).compactMap { calendrier.date(byAdding: .day, value: $0, to: debut) }
    }
}
