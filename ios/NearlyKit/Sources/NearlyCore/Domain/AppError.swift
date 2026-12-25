import Foundation

public enum AppError: Error, Equatable, Sendable {
  case offline
  case sessionExpired
  case rateLimited
  case invalidEmail
  case invalidCode
  case signInUnavailable
  case consentOutdated
  case accountStateChanged
  case profile(ProfileIssue)
  case unexpected

  /// Wraps anything thrown by a service without leaking technical details to the UI.
  public static func wrap(_ error: any Error) -> AppError { (error as? AppError) ?? .unexpected }
}

public enum ProfileIssue: String, Error, Equatable, Sendable, CaseIterable {
  case displayName = "display_name_invalid"
  case city = "city_invalid"
  case bioTooLong = "bio_too_long"
  case bioContactInfo = "bio_contains_contact_info"
  case intent = "intent_invalid"
  case interests = "interests_invalid"
  case birthDate = "birth_date_invalid"
}
