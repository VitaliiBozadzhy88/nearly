import Foundation
import Observation

@MainActor @Observable
public final class ConsentModel {
  public let documents: [LegalDocument]
  public private(set) var accepted: Set<LegalDocument.Kind> = []
  public private(set) var isWorking = false
  public private(set) var error: AppError?
  private let session: SessionModel

  public init(documents: [LegalDocument], session: SessionModel) {
    self.documents = documents
    self.session = session
  }

  public var canContinue: Bool { !isWorking && !documents.isEmpty && accepted == Set(documents.map(\.kind)) }

  public func set(_ kind: LegalDocument.Kind, accepted isAccepted: Bool) {
    if isAccepted { accepted.insert(kind) } else { accepted.remove(kind) }
  }

  public func submit() async {
    guard canContinue else { return }
    isWorking = true
    error = nil
    defer { isWorking = false }
    do { session.apply(try await session.accounts.accept(documents)) } catch {
      self.error = await session.handle(error)
    }
  }
}
