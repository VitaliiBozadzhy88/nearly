import NearlyCore
import SwiftUI

struct RootView: View {
  @Environment(SessionModel.self) private var session

  var body: some View {
    content
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color.nearlyBackground)
      .task { await session.observeAuth() }
  }

  @ViewBuilder private var content: some View {
    switch session.phase {
    case .launching:
      ProgressView("Loading")
    case .signedOut:
      WelcomeView()
    case .failed(let error):
      StatusScreen(icon: "wifi.exclamationmark", title: "We couldn’t load your account", message: error.message) {
        Button("Try again") { Task { await session.retry() } }.buttonStyle(.nearlyPrimary)
        SignOutButton()
      }
    case .account(let state):
      account(state)
    }
  }

  @ViewBuilder private func account(_ state: AccountState) -> some View {
    switch state {
    case .consentRequired(let documents):
      // A republished document must restart the screen with nothing pre-accepted.
      ConsentView(documents: documents, session: session).id(documents)
    case .profileRequired:
      ProfileSetupView(session: session)
    case .complete(let profile):
      MainTabView(profile: profile)
    case .underAge:
      StatusScreen(
        icon: "person.crop.circle.badge.xmark", title: "NEARLY is for adults",
        message: "You need to be 18 or older to use NEARLY, so this account can’t continue."
      ) {
        SupportLink()
        AccountExitButtons()
      }
    case .suspended:
      StatusScreen(
        icon: "pause.circle", title: "Your account is suspended",
        message: "Our team is reviewing activity on your account. You can’t use NEARLY in the meantime."
      ) {
        SupportLink()
        AccountExitButtons()
      }
    case .banned:
      StatusScreen(
        icon: "nosign", title: "Your account is closed",
        message: "This account was closed for breaking our Community Guidelines."
      ) {
        SupportLink()
        AccountExitButtons()
      }
    case .legalUnavailable:
      StatusScreen(
        icon: "doc.text", title: "Not open yet",
        message: "NEARLY isn’t accepting new members at the moment. Please try again later."
      ) {
        Button("Try again") { Task { await session.retry() } }.buttonStyle(.nearlyPrimary)
        AccountExitButtons()
      }
    }
  }
}
