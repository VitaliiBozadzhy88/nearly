import Foundation

/// A calendar date without a time zone, so a birthday never shifts by a day in transit.
public struct BirthDate: Equatable, Sendable {
  public let year: Int
  public let month: Int
  public let day: Int

  public init(year: Int, month: Int, day: Int) {
    self.year = year
    self.month = month
    self.day = day
  }

  /// Reads the day shown to the person by a date picker working in `calendar`.
  public init(_ date: Date, calendar: Calendar = .current) {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = calendar.timeZone
    let c = gregorian.dateComponents([.year, .month, .day], from: date)
    self.init(year: c.year ?? 0, month: c.month ?? 0, day: c.day ?? 0)
  }

  /// Uses the UTC day, exactly as the server does, so both sides agree on a birthday.
  public func age(at now: Date) -> Int {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    let today = BirthDate(now, calendar: utc)
    let hadBirthday = (today.month, today.day) >= (month, day)
    return today.year - year - (hadBirthday ? 0 : 1)
  }

  public var isoString: String {
    func pad(_ n: Int, _ width: Int) -> String {
      let s = String(n)
      return String(repeating: "0", count: max(0, width - s.count)) + s
    }
    return "\(pad(year, 4))-\(pad(month, 2))-\(pad(day, 2))"
  }
}
