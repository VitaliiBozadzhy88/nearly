import Foundation

public enum AuthEvent: Equatable, Sendable {
  case signedIn(UUID)
  case signedOut
}

public protocol AuthService: Sendable {
  /// Emits the restored session (or `.signedOut`) first, then every change.
  func events() -> AsyncStream<AuthEvent>
  func sendEmailCode(to email: String) async throws
  func verifyEmailCode(_ code: String, email: String) async throws
  func signInWithApple(idToken: String, rawNonce: String) async throws
  func signOut() async throws
}

public protocol AccountRepository: Sendable {
  func account() async throws -> AccountState
  /// Current published legal texts. Readable without signing in.
  func legalDocuments() async throws -> [LegalDocument]
  func accept(_ documents: [LegalDocument]) async throws -> AccountState
  func interests() async throws -> [Interest]
  func createProfile(_ draft: ProfileDraft, birthDate: BirthDate) async throws -> AccountState
  func updateProfile(_ draft: ProfileDraft) async throws -> AccountState
  func deleteAccount() async throws
}
