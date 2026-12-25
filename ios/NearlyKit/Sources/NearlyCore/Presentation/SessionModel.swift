import Foundation
import Observation

/// Root state machine: decides which part of the app is on screen.
@MainActor @Observable
public final class SessionModel {
  public enum Phase: Equatable {
    case launching
    case signedOut
    case account(AccountState)
    case failed(AppError)
  }

  public private(set) var phase: Phase = .launching
  /// Given name from Sign in with Apple, offered once so people do not retype it.
  public var suggestedName: String?

  public let auth: any AuthService
  public let accounts: any AccountRepository
  private var userID: UUID?

  public init(auth: any AuthService, accounts: any AccountRepository) {
    self.auth = auth
    self.accounts = accounts
  }

  /// Runs for the lifetime of the root view.
  public func observeAuth() async {
    for await event in auth.events() {
      switch event {
      case .signedOut:
        reset()
      case .signedIn(let id):
        // The SDK repeats this event; reloading would throw away what is being typed.
        if id == userID, case .account = phase { continue }
        userID = id
        phase = .launching
        await reload()
      }
    }
  }

  public func reload() async {
    guard let requested = userID else { return }
    do {
      let state = try await accounts.account()
      guard userID == requested else { return }
      phase = .account(state)
    } catch {
      guard userID == requested else { return }
      let failure = AppError.wrap(error)
      if failure == .sessionExpired { await endSession() } else { phase = .failed(failure) }
    }
  }

  /// Pull-to-refresh: keeps the current screen when the network is unavailable.
  public func refresh() async -> AppError? {
    guard let requested = userID else { return nil }
    do {
      let state = try await accounts.account()
      if userID == requested { phase = .account(state) }
      return nil
    } catch {
      return await handle(error)
    }
  }

  public func retry() async {
    phase = .launching
    await reload()
  }

  public func apply(_ state: AccountState) {
    guard userID != nil else { return }
    phase = .account(state)
  }

  /// Shared reaction of all screens to an error. Returns the error still worth showing inline.
  public func handle(_ error: any Error) async -> AppError? {
    let failure = AppError.wrap(error)
    switch failure {
    case .sessionExpired:
      await endSession()
      return nil
    case .accountStateChanged, .consentOutdated:
      await reload()
      return failure
    default:
      return failure
    }
  }

  public func signOut() async throws {
    try await auth.signOut()
    reset()
  }

  public func deleteAccount() async throws {
    try await accounts.deleteAccount()
    await endSession()
  }

  private func endSession() async {
    // The server session may already be gone; the local one must go either way.
    try? await auth.signOut()
    reset()
  }

  private func reset() {
    userID = nil
    suggestedName = nil
    phase = .signedOut
  }
}
