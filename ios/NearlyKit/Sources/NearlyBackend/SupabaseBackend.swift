import Foundation
import NearlyCore
import Supabase

/// Composition root for everything that talks to Supabase.
public struct SupabaseBackend: Sendable {
  public let auth: any AuthService
  public let accounts: any AccountRepository

  public init(_ configuration: BackendConfiguration) {
    #if canImport(Security)
      // On Apple platforms the SDK keeps the session in the Keychain by default.
      let options = SupabaseClientOptions(auth: .init(emitLocalSessionAsInitialSession: true))
      let client = SupabaseClient(
        supabaseURL: configuration.url, supabaseKey: configuration.publishableKey, options: options)
    #else
      let options = SupabaseClientOptions(
        auth: .init(storage: InMemoryAuthStorage(), emitLocalSessionAsInitialSession: true))
      let client = SupabaseClient(
        supabaseURL: configuration.url, supabaseKey: configuration.publishableKey, options: options)
    #endif
    self.init(client: client)
  }

  init(client: SupabaseClient) {
    auth = SupabaseAuthService(client: client)
    accounts = SupabaseAccountRepository(client: client)
  }
}

func mappingErrors<T>(_ work: () async throws -> T) async throws -> T {
  do { return try await work() } catch { throw ErrorMapper.map(error) }
}

struct SupabaseAuthService: AuthService {
  let client: SupabaseClient

  func events() -> AsyncStream<AuthEvent> {
    AsyncStream { continuation in
      let task = Task {
        for await (event, session) in client.auth.authStateChanges {
          switch event {
          case .initialSession, .signedIn:
            continuation.yield(session.map { .signedIn($0.user.id) } ?? .signedOut)
          case .signedOut, .userDeleted:
            continuation.yield(.signedOut)
          default:
            break
          }
        }
        continuation.finish()
      }
      continuation.onTermination = { _ in task.cancel() }
    }
  }

  func sendEmailCode(to email: String) async throws {
    try await mappingErrors { try await client.auth.signInWithOTP(email: email, shouldCreateUser: true) }
  }

  func verifyEmailCode(_ code: String, email: String) async throws {
    _ = try await mappingErrors { try await client.auth.verifyOTP(email: email, token: code, type: .email) }
  }

  func signInWithApple(idToken: String, rawNonce: String) async throws {
    _ = try await mappingErrors {
      try await client.auth.signInWithIdToken(
        credentials: OpenIDConnectCredentials(provider: .apple, idToken: idToken, nonce: rawNonce))
    }
  }

  func signOut() async throws {
    // Local scope: signing out here must not sign the person out on their other devices.
    try await mappingErrors { try await client.auth.signOut(scope: .local) }
  }
}

struct SupabaseAccountRepository: AccountRepository {
  let client: SupabaseClient

  func account() async throws -> AccountState {
    try await mappingErrors {
      let dto: AccountDTO = try await client.rpc("get_my_account").execute().value
      return try dto.domain()
    }
  }

  func legalDocuments() async throws -> [LegalDocument] {
    try await mappingErrors {
      let rows: [AccountDTO.Document] = try await client.from("legal_documents")
        .select("document,version,url").eq("is_current", value: true).order("document").execute().value
      return try rows.map { try $0.domain() }
    }
  }

  func accept(_ documents: [LegalDocument]) async throws -> AccountState {
    try await call("accept_documents", ConsentParams(documents))
  }

  func interests() async throws -> [Interest] {
    try await mappingErrors {
      let rows: [InterestDTO] = try await client.from("interests").select("id,label").order("sort_order")
        .execute().value
      return rows.map { Interest(id: $0.id, label: $0.label) }
    }
  }

  func createProfile(_ draft: ProfileDraft, birthDate: BirthDate) async throws -> AccountState {
    try await call("create_profile", ProfileParams(draft, birthDate: birthDate))
  }

  func updateProfile(_ draft: ProfileDraft) async throws -> AccountState {
    try await call("update_profile", ProfileParams(draft, birthDate: nil))
  }

  func deleteAccount() async throws {
    _ = try await mappingErrors { try await client.rpc("delete_my_account").execute() }
  }

  private func call(_ function: String, _ params: some Encodable & Sendable) async throws -> AccountState {
    try await mappingErrors {
      let dto: AccountDTO = try await client.rpc(function, params: params).execute().value
      return try dto.domain()
    }
  }
}

#if !canImport(Security)
  /// Lets the package build and be tested on Linux. Never compiled into the iOS app.
  final class InMemoryAuthStorage: AuthLocalStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Data] = [:]
    func store(key: String, value: Data) throws { lock.withLock { values[key] = value } }
    func retrieve(key: String) throws -> Data? { lock.withLock { values[key] } }
    func remove(key: String) throws { lock.withLock { _ = values.removeValue(forKey: key) } }
  }
#endif
