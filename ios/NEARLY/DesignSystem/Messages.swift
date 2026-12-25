import NearlyCore
import SwiftUI

extension AppError {
  var message: LocalizedStringKey {
    switch self {
    case .offline: "You seem to be offline. Check your connection and try again."
    case .sessionExpired: "Please sign in again."
    case .rateLimited: "Too many attempts. Please wait a little and try again."
    case .invalidEmail: "We can’t send a code to this address."
    case .invalidCode: "That code is wrong or has expired."
    case .signInUnavailable: "This way of signing in isn’t available right now. Please try another one."
    case .consentOutdated: "Our terms have just been updated. Please review them again."
    case .accountStateChanged: "Your account has changed. We’ve refreshed it."
    case .profile(let issue): issue.message
    case .unexpected: "Something went wrong on our side. Please try again."
    }
  }
}

extension ProfileIssue {
  var message: LocalizedStringKey {
    switch self {
    case .displayName: "Use 2–30 letters, without numbers or contact details."
    case .city: "Enter a city or area, without numbers."
    case .bioTooLong: "Your bio can have up to 500 characters."
    case .bioContactInfo: "Leave out links, phone numbers and social handles."
    case .intent: "Choose what you’re looking for."
    case .interests: "Choose 3 to 8 interests."
    case .birthDate: "Enter your date of birth."
    }
  }
}

extension RelationshipIntent {
  var title: LocalizedStringKey {
    switch self {
    case .longTerm: "A long-term relationship"
    case .dating: "Dating"
    case .friendshipFirst: "Friendship first"
    case .openToSee: "Open to see"
    }
  }
}

extension LegalDocument.Kind {
  var title: LocalizedStringKey {
    switch self {
    case .terms: "Terms of Service"
    case .privacy: "Privacy Policy"
    case .communityGuidelines: "Community Guidelines"
    }
  }
}
