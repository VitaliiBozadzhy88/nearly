import Foundation
import NearlyCore

/// Wire format of the account RPCs. Kept apart from the domain so the API can evolve.
struct AccountDTO: Decodable {
  struct Document: Decodable {
    let document: String
    let version: String
    let url: String

    func domain() throws -> LegalDocument {
      guard let kind = LegalDocument.Kind(rawValue: document), let url = URL(string: url) else {
        throw AppError.unexpected
      }
      return LegalDocument(kind: kind, version: version, url: url)
    }
  }
  struct Profile: Decodable {
    let display_name: String
    let age: Int
    let bio: String
    let city_label: String
    let intent: String
    let moderation_status: String
    let interest_ids: [String]
  }
  let step: String
  let pending_documents: [Document]
  let profile: Profile?

  func domain() throws -> AccountState {
    switch step {
    case "consent_required":
      return .consentRequired(try pending_documents.map { try $0.domain() })
    case "profile_required": return .profileRequired
    case "under_age": return .underAge
    case "suspended": return .suspended
    case "banned": return .banned
    case "legal_unavailable": return .legalUnavailable
    case "complete":
      guard let p = profile, let intent = RelationshipIntent(rawValue: p.intent),
        let status = ModerationStatus(rawValue: p.moderation_status)
      else { throw AppError.unexpected }
      return .complete(
        MyProfile(
          displayName: p.display_name, age: p.age, bio: p.bio, city: p.city_label, intent: intent,
          interestIDs: p.interest_ids, moderationStatus: status))
    default: throw AppError.unexpected
    }
  }
}

struct InterestDTO: Decodable {
  let id: String
  let label: String
}

struct ProfileParams: Encodable {
  let p_display_name: String
  let p_city_label: String
  let p_bio: String
  let p_intent: String?
  let p_interest_ids: [String]
  /// Omitted from the payload when nil, which selects the update function's signature.
  let p_birth_date: String?

  init(_ draft: ProfileDraft, birthDate: BirthDate?) {
    let d = draft.normalized
    p_display_name = d.displayName
    p_city_label = d.city
    p_bio = d.bio
    p_intent = d.intent?.rawValue
    p_interest_ids = d.interestIDs
    p_birth_date = birthDate?.isoString
  }
}

struct ConsentParams: Encodable {
  let p_documents: [String: String]
  init(_ documents: [LegalDocument]) {
    p_documents = Dictionary(documents.map { ($0.kind.rawValue, $0.version) }, uniquingKeysWith: { $1 })
  }
}
