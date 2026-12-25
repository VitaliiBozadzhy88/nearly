import Foundation

@testable import NearlyCore

final class FakeAuth: AuthService, @unchecked Sendable {
  let stream: AsyncStream<AuthEvent>
  let emit: AsyncStream<AuthEvent>.Continuation
  var failure: AppError?
  var sentTo: [String] = []
  var verified: [String] = []
  var signOuts = 0
  init() { (stream, emit) = AsyncStream.makeStream() }
  func events() -> AsyncStream<AuthEvent> { stream }
  func sendEmailCode(to email: String) async throws {
    if let failure { throw failure }
    sentTo.append(email)
  }
  func verifyEmailCode(_ code: String, email: String) async throws {
    if let failure { throw failure }
    verified.append("\(email):\(code)")
  }
  func signInWithApple(idToken: String, rawNonce: String) async throws { if let failure { throw failure } }
  func signOut() async throws { signOuts += 1 }
}

final class FakeAccounts: AccountRepository, @unchecked Sendable {
  var state: Result<AccountState, AppError> = .success(.profileRequired)
  var mutation: Result<AccountState, AppError> = .success(.profileRequired)
  var loads = 0
  var created: [(ProfileDraft, BirthDate)] = []
  var updated: [ProfileDraft] = []
  var accepted: [[LegalDocument]] = []
  var deleted = 0
  func account() async throws -> AccountState {
    loads += 1
    return try state.get()
  }
  func legalDocuments() async throws -> [LegalDocument] { [] }
  func accept(_ documents: [LegalDocument]) async throws -> AccountState {
    accepted.append(documents)
    return try mutation.get()
  }
  func interests() async throws -> [Interest] { [Interest(id: "coffee", label: "Coffee")] }
  func createProfile(_ draft: ProfileDraft, birthDate: BirthDate) async throws -> AccountState {
    created.append((draft, birthDate))
    return try mutation.get()
  }
  func updateProfile(_ draft: ProfileDraft) async throws -> AccountState {
    updated.append(draft)
    return try mutation.get()
  }
  func deleteAccount() async throws { deleted += 1 }
}

func validDraft() -> ProfileDraft {
  var d = ProfileDraft()
  d.displayName = "Anna"
  d.city = "Copenhagen"
  d.intent = .dating
  d.interestIDs = ["coffee", "art", "film"]
  return d
}

func sampleProfile(_ status: ModerationStatus = .pending) -> MyProfile {
  MyProfile(
    displayName: "Anna", age: 31, bio: "", city: "Copenhagen", intent: .dating,
    interestIDs: ["coffee", "art", "film"], moderationStatus: status)
}

func utc(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
  var c = Calendar(identifier: .gregorian)
  c.timeZone = TimeZone(identifier: "UTC")!
  return c.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

/// A session already signed in and showing `state`.
@MainActor func makeSession(_ state: AccountState) async -> (SessionModel, FakeAuth, FakeAccounts) {
  let auth = FakeAuth()
  let accounts = FakeAccounts()
  accounts.state = .success(state)
  let session = SessionModel(auth: auth, accounts: accounts)
  auth.emit.yield(.signedIn(UUID()))
  auth.emit.finish()
  await session.observeAuth()
  return (session, auth, accounts)
}

final class TestClock: @unchecked Sendable {
  var now: Date
  init(_ now: Date) { self.now = now }
}
