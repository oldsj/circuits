import Foundation

/// What to tell somebody about the build they have. ../README.md says what the app adds.
enum BuildAge: Equatable {
    case fine
    /// TestFlight builds stop after 90 days. From day 76 on, the app says how many are left.
    case daysLeft(Int)
    /// The server needs a newer one.
    case tooOld

    /// `build` is the app's own, `oldest` what the server still works with, or nil without an answer. When something
    /// isn't clear the build is fine, so that nobody is locked out by mistake.
    init(build: String, oldest: Int?, testFlight: Bool, now: Date) {
        self = .fine
        guard let number = Int(build), let made = Self.date(number) else { return }
        // An oldest build that nobody can have yet is a typing mistake.
        if let oldest, number < oldest, let needed = Self.date(oldest), needed <= now {
            self = .tooOld
        } else if testFlight {
            let days = Int(now.timeIntervalSince(made) / 86400)
            if days >= 76 { self = .daysLeft(max(0, 90 - days)) }
        }
    }

    /// Release builds are numbered by their time in UTC, such as 202612240602. Any other number has no date.
    private static func date(_ build: Int) -> Date? {
        guard (1_000_0000_0000..<10_000_0000_0000).contains(build) else { return nil }
        let parts = DateComponents(
            year: build / 1_0000_0000, month: build / 100_0000 % 100, day: build / 1_0000 % 100,
            hour: build / 100 % 100, minute: build % 100)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        guard parts.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: parts)
    }
}
