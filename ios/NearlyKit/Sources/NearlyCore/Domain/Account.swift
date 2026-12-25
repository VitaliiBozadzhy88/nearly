import Foundation

public enum RelationshipIntent: String, CaseIterable, Codable, Sendable, Identifiable {
  case longTerm = "long_term"
  case dating
  case friendshipFirst = "friendship_first"
  case openToSee = "open_to_see"
  public var id: String { rawValue }
}

public enum ModerationStatus: String, Codable, Sendable { case pending, approved, rejected }

public struct Interest: Identifiable, Hashable, Sendable {
  public let id: String
  public let label: String
  public init(id: String, label: String) {
    self.id = id
    self.label = label
  }
}

public struct LegalDocument: Identifiable, Hashable, Sendable {
  public enum Kind: String, CaseIterable, Sendable {
    case terms, privacy
    case communityGuidelines = "community_guidelines"
  }
  public let kind: Kind
  public let version: String
  public let url: URL
  public var id: Kind { kind }
  public init(kind: Kind, version: String, url: URL) {
    self.kind = kind
    self.version = version
    self.url = url
  }
}

/// The signed-in member's own profile. `age` is derived from a self-declared date and is not verified.
public struct MyProfile: Equatable, Sendable {
  public var displayName: String
  public var age: Int
  public var bio: String
  public var city: String
  public var intent: RelationshipIntent
  public var interestIDs: [String]
  public var moderationStatus: ModerationStatus

  public init(
    displayName: String, age: Int, bio: String, city: String, intent: RelationshipIntent,
    interestIDs: [String], moderationStatus: ModerationStatus
  ) {
    self.displayName = displayName
    self.age = age
    self.bio = bio
    self.city = city
    self.intent = intent
    self.interestIDs = interestIDs
    self.moderationStatus = moderationStatus
  }
}

/// Where the account stands. The server decides; the client only renders it.
public enum AccountState: Equatable, Sendable {
  case consentRequired([LegalDocument])
  case profileRequired
  case complete(MyProfile)
  case underAge
  case suspended
  case banned
  /// The operator has not published the legal documents yet.
  case legalUnavailable
}
