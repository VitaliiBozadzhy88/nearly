import Foundation
import Observation

/// Drives both first-time setup and later editing.
@MainActor @Observable
public final class ProfileEditorModel {
  public enum Mode: Equatable { case create, edit }
  public enum InterestsState: Equatable { case loading, loaded([Interest]), failed(AppError) }

  public let mode: Mode
  public var draft: ProfileDraft
  /// Nil until the person picks a date; a preset default would invite careless answers.
  public var birthDate: BirthDate?
  public private(set) var interests: InterestsState = .loading
  public private(set) var isWorking = false
  public private(set) var error: AppError?
  /// Issues are shown only after the first attempt to save.
  public private(set) var showsIssues = false
  /// Set when the age must be confirmed: it cannot be changed later, and under 18 locks the account.
  public private(set) var ageToConfirm: Int?
  public private(set) var didSave = false

  private let session: SessionModel
  private let now: @Sendable () -> Date

  public init(session: SessionModel, now: @escaping @Sendable () -> Date = { Date() }) {
    self.session = session
    self.now = now
    if case .account(.complete(let profile)) = session.phase {
      mode = .edit
      draft = ProfileDraft(profile)
    } else {
      mode = .create
      draft = ProfileDraft()
      draft.displayName = session.suggestedName ?? ""
    }
  }

  public var visibleIssues: [ProfileIssue] { showsIssues ? currentIssues : [] }

  private var currentIssues: [ProfileIssue] {
    var found = draft.issues
    if mode == .create {
      let age = birthDate?.age(at: now())
      if age.map({ !(0...110).contains($0) }) ?? true { found.append(.birthDate) }
    }
    return found
  }

  public func loadInterests() async {
    if case .loaded = interests { return }
    interests = .loading
    do { interests = .loaded(try await session.accounts.interests()) } catch {
      if let failure = await session.handle(error) { interests = .failed(failure) }
    }
  }

  public func save() async {
    guard !isWorking else { return }
    showsIssues = true
    error = nil
    guard currentIssues.isEmpty else { return }
    if mode == .create {
      ageToConfirm = birthDate?.age(at: now())
    } else {
      let draft = draft
      await submit { try await self.session.accounts.updateProfile(draft) }
    }
  }

  public func cancelAgeConfirmation() { ageToConfirm = nil }

  public func confirmAge() async {
    // SwiftUI clears the alert binding before the button's task runs, so `ageToConfirm` may already be nil.
    guard mode == .create, currentIssues.isEmpty, let birthDate else { return }
    ageToConfirm = nil
    let draft = draft
    await submit { try await self.session.accounts.createProfile(draft, birthDate: birthDate) }
  }

  private func submit(_ work: () async throws -> AccountState) async {
    guard !isWorking else { return }
    isWorking = true
    defer { isWorking = false }
    do {
      let state = try await work()
      didSave = true
      session.apply(state)
    } catch {
      self.error = await session.handle(error)
    }
  }
}
