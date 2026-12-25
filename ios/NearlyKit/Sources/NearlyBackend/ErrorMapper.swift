import Foundation
import NearlyCore
import Supabase

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

enum ErrorMapper {
  static func map(_ error: any Error) -> AppError {
    if let known = error as? AppError { return known }
    if let urlError = error as? URLError { return map(urlError) }
    if let postgrest = error as? PostgrestError { return map(code: postgrest.code, message: postgrest.message) }
    if let authError = error as? AuthError { return map(authError) }
    return .unexpected
  }

  static func map(_ error: URLError) -> AppError {
    switch error.code {
    case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotConnectToHost, .cannotFindHost,
      .dnsLookupFailed, .dataNotAllowed:
      return .offline
    default: return .unexpected
    }
  }

  static func map(code: String?, message: String) -> AppError {
    // PGRST301-303: PostgREST rejected the JWT. 28000: our require_user().
    if ["28000", "PGRST301", "PGRST302", "PGRST303"].contains(code) { return .sessionExpired }
    guard code == "P0001" else { return .unexpected }
    if message == "rate_limited" { return .rateLimited }
    if message == "consent_outdated" { return .consentOutdated }
    if message.hasPrefix("step_") { return .accountStateChanged }
    if let issue = ProfileIssue(rawValue: message) { return .profile(issue) }
    return .unexpected
  }

  static func map(_ error: AuthError) -> AppError {
    switch error {
    case .sessionMissing: return .sessionExpired
    case .api(_, let code, _, _):
      switch code {
      case .otpExpired, .invalidCredentials: return .invalidCode
      case .overEmailSendRateLimit, .overRequestRateLimit: return .rateLimited
      case .validationFailed, .emailAddressNotAuthorized: return .invalidEmail
      case .sessionNotFound, .sessionExpired, .refreshTokenNotFound, .refreshTokenAlreadyUsed, .userNotFound:
        return .sessionExpired
      case .providerDisabled, .emailProviderDisabled, .signupDisabled, .unexpectedAudience, .userBanned:
        return .signInUnavailable
      default: return .unexpected
      }
    default: return .unexpected
    }
  }
}
