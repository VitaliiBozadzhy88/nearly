import Foundation
import Observation

@MainActor @Observable
public final class SignInModel {
  public enum Step: Equatable { case email, code(sentTo: String) }

  public var email = ""
  public var code = ""
  public var confirmsAdult = false
  public private(set) var step: Step = .email
  public private(set) var isWorking = false
  public private(set) var error: AppError?
  public private(set) var resendAvailableAt: Date?

  /// Supabase allows one code per address every 60 seconds.
  public static let resendInterval: TimeInterval = 60
  public static let codeLength = 6

  private let auth: any AuthService
  private let now: @Sendable () -> Date

  public init(auth: any AuthService, now: @escaping @Sendable () -> Date = { Date() }) {
    self.auth = auth
    self.now = now
  }

  public var canSendCode: Bool { confirmsAdult && !isWorking && Self.isPlausibleEmail(normalizedEmail) }
  public var canVerify: Bool { !isWorking && code.count == Self.codeLength }

  public func resendWait(at date: Date) -> Int {
    guard let resendAvailableAt else { return 0 }
    return max(0, Int(resendAvailableAt.timeIntervalSince(date).rounded(.up)))
  }

  public func sendCode() async {
    guard canSendCode else { return }
    let address = normalizedEmail
    await perform {
      try await self.auth.sendEmailCode(to: address)
      self.resendAvailableAt = self.now().addingTimeInterval(Self.resendInterval)
      self.code = ""
      self.step = .code(sentTo: address)
    }
  }

  public func resend() async {
    guard case .code(let address) = step, resendWait(at: now()) == 0 else { return }
    await perform {
      try await self.auth.sendEmailCode(to: address)
      self.resendAvailableAt = self.now().addingTimeInterval(Self.resendInterval)
    }
  }

  public func setCode(_ value: String) {
    code = String(value.filter { $0.isASCII && $0.isNumber }.prefix(Self.codeLength))
  }

  public func verify() async {
    guard canVerify, case .code(let address) = step else { return }
    let entered = code
    await perform { try await self.auth.verifyEmailCode(entered, email: address) }
    if error != nil { code = "" }
  }

  public func changeEmail() {
    step = .email
    code = ""
    error = nil
  }

  public func signInWithApple(idToken: String, rawNonce: String) async {
    guard confirmsAdult else { return }
    await perform { try await self.auth.signInWithApple(idToken: idToken, rawNonce: rawNonce) }
  }

  public func reportAppleFailure() { error = .signInUnavailable }

  private var normalizedEmail: String {
    email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
  }

  static func isPlausibleEmail(_ text: String) -> Bool {
    text.count <= 254
      && text.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]{2,}$"#, options: .regularExpression) != nil
  }

  private func perform(_ work: () async throws -> Void) async {
    guard !isWorking else { return }
    isWorking = true
    error = nil
    defer { isWorking = false }
    do { try await work() } catch { self.error = AppError.wrap(error) }
  }
}
