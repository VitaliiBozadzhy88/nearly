import Foundation
import NearlyCore
import Testing

@testable import NearlyBackend

@Suite struct ContractTests {
  // Captured verbatim from private.get_my_account() on PostgreSQL 17.
  static let consent = #"{"step": "consent_required", "profile": null, "pending_documents": [{"url": "https://example.com/nearly/terms", "version": "local-placeholder", "document": "terms"}, {"url": "https://example.com/nearly/privacy", "version": "local-placeholder", "document": "privacy"}, {"url": "https://example.com/nearly/guidelines", "version": "local-placeholder", "document": "community_guidelines"}]}"#
  static let profileRequired = #"{"step": "profile_required", "profile": null, "pending_documents": []}"#
  static let complete = #"{"step": "complete", "profile": {"age": 31, "bio": "Slow mornings.", "intent": "dating", "city_label": "Copenhagen", "display_name": "Anna", "interest_ids": ["coffee", "art", "film"], "moderation_status": "pending"}, "pending_documents": []}"#

  static func decode(_ json: String) throws -> AccountState {
    try JSONDecoder().decode(AccountDTO.self, from: Data(json.utf8)).domain()
  }

  @Test func decodesRealServerPayloads() throws {
    guard case .consentRequired(let docs) = try Self.decode(Self.consent) else {
      Issue.record("wrong step")
      return
    }
    #expect(Set(docs.map(\.kind)) == Set(LegalDocument.Kind.allCases))
    #expect(try Self.decode(Self.profileRequired) == .profileRequired)
    guard case .complete(let profile) = try Self.decode(Self.complete) else {
      Issue.record("wrong step")
      return
    }
    #expect(profile.displayName == "Anna")
    #expect(profile.interestIDs == ["coffee", "art", "film"])
    #expect(profile.moderationStatus == .pending)
  }

  @Test func unknownStepFailsInsteadOfGuessing() {
    #expect(throws: AppError.unexpected) {
      try Self.decode(#"{"step":"new","pending_documents":[],"profile":null}"#)
    }
  }

  @Test func parametersMatchSQLArgumentNames() throws {
    var draft = ProfileDraft()
    draft.displayName = " Anna "
    draft.city = "Copenhagen"
    draft.intent = .longTerm
    draft.interestIDs = ["coffee"]
    func object(_ value: some Encodable) throws -> [String: Any] {
      try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any] ?? [:]
    }
    let update = try object(ProfileParams(draft, birthDate: nil))
    #expect(Set(update.keys) == ["p_display_name", "p_city_label", "p_bio", "p_intent", "p_interest_ids"])
    #expect(update["p_display_name"] as? String == "Anna")
    #expect(update["p_intent"] as? String == "long_term")
    let create = try object(ProfileParams(draft, birthDate: BirthDate(year: 1995, month: 5, day: 5)))
    #expect(create["p_birth_date"] as? String == "1995-05-05")
    #expect(create.count == 6)
  }
}

@Suite struct ErrorMapperTests {
  @Test func mapsServerCodes() {
    #expect(ErrorMapper.map(code: "28000", message: "not_authenticated") == .sessionExpired)
    #expect(ErrorMapper.map(code: "PGRST303", message: "JWT expired") == .sessionExpired)
    #expect(ErrorMapper.map(code: "P0001", message: "rate_limited") == .rateLimited)
    #expect(ErrorMapper.map(code: "P0001", message: "step_suspended") == .accountStateChanged)
    #expect(ErrorMapper.map(code: "P0001", message: "consent_outdated") == .consentOutdated)
    #expect(ErrorMapper.map(code: "42501", message: "rate_limited") == .unexpected)
    for issue in ProfileIssue.allCases {
      #expect(ErrorMapper.map(code: "P0001", message: issue.rawValue) == .profile(issue))
    }
  }

  @Test func mapsConnectivity() {
    #expect(ErrorMapper.map(URLError(.notConnectedToInternet) as any Error) == .offline)
    #expect(ErrorMapper.map(URLError(.badServerResponse) as any Error) == .unexpected)
  }
}

@Suite struct ConfigurationTests {
  static func jwt(_ role: String) -> String {
    "x." + Data("{\"role\":\"\(role)\"}".utf8).base64EncodedString().replacingOccurrences(of: "=", with: "") + ".y"
  }

  @Test func acceptsPublicKeysOnly() {
    let url = "https://abc.supabase.co"
    #expect(BackendConfiguration(url: url, publishableKey: "sb_publishable_x") != nil)
    #expect(BackendConfiguration(url: url, publishableKey: Self.jwt("anon")) != nil)
    #expect(BackendConfiguration(url: url, publishableKey: Self.jwt("service_role")) == nil)
    #expect(BackendConfiguration(url: url, publishableKey: "sb_secret_x") == nil)
  }

  @Test func rejectsMissingOrInsecureEndpoints() {
    #expect(BackendConfiguration(url: "", publishableKey: "k") == nil)
    #expect(BackendConfiguration(url: "https://abc.supabase.co", publishableKey: "") == nil)
    #expect(BackendConfiguration(url: "http://abc.supabase.co", publishableKey: "k") == nil)
    #expect(BackendConfiguration(url: "http://localhost:54321", publishableKey: "k") != nil)
  }
}
