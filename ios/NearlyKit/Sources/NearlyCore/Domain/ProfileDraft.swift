import Foundation

/// Editable profile fields. Validation mirrors `private.validate_profile`; the server stays authoritative.
public struct ProfileDraft: Equatable, Sendable {
  public static let minimumAge = 18
  public static let nameLength = 2...30
  public static let cityLength = 2...60
  public static let bioLimit = 500
  public static let interestCount = 3...8

  public var displayName = ""
  public var city = ""
  public var bio = ""
  public var intent: RelationshipIntent?
  public var interestIDs: [String] = []

  public init() {}

  public init(_ profile: MyProfile) {
    displayName = profile.displayName
    city = profile.city
    bio = profile.bio
    intent = profile.intent
    interestIDs = profile.interestIDs
  }

  public mutating func toggleInterest(_ id: String) {
    if let index = interestIDs.firstIndex(of: id) {
      interestIDs.remove(at: index)
    } else if interestIDs.count < Self.interestCount.upperBound {
      interestIDs.append(id)
    }
  }

  public var normalized: ProfileDraft {
    var copy = self
    copy.displayName = Self.normalizeLine(displayName)
    copy.city = Self.normalizeLine(city)
    copy.bio = bio.trimmingCharacters(in: .whitespacesAndNewlines)
    return copy
  }

  public var issues: [ProfileIssue] {
    let d = normalized
    var found: [ProfileIssue] = []
    if !Self.isValidLine(d.displayName, length: Self.nameLength) { found.append(.displayName) }
    if !Self.isValidLine(d.city, length: Self.cityLength) { found.append(.city) }
    // PostgreSQL counts code points, not grapheme clusters.
    if d.bio.unicodeScalars.count > Self.bioLimit { found.append(.bioTooLong) }
    if Self.containsContactInfo(d.bio) { found.append(.bioContactInfo) }
    if d.intent == nil { found.append(.intent) }
    if !Self.interestCount.contains(Set(d.interestIDs).count) || Set(d.interestIDs).count != d.interestIDs.count {
      found.append(.interests)
    }
    return found
  }

  static func normalizeLine(_ text: String) -> String {
    text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  static func isValidLine(_ text: String, length: ClosedRange<Int>) -> Bool {
    length.contains(text.unicodeScalars.count)
      && text.range(of: "[0-9<>]", options: .regularExpression) == nil
      && !containsContactInfo(text)
  }

  static func containsContactInfo(_ text: String) -> Bool {
    let pattern =
      #"(https?://|www\.|[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}|(^|\s)@[a-z0-9_.]{3,}|([0-9][\s().-]*){7,})"#
    return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
  }
}
