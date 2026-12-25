import NearlyBackend
import NearlyCore
import SwiftUI

@main
struct NearlyApp: App {
  @State private var dependencies = AppDependencies()

  var body: some Scene {
    WindowGroup {
      Group {
        if let session = dependencies.session {
          RootView().environment(session)
        } else {
          BackendMissingView()
        }
      }
      .tint(Color.nearlySignal)
    }
  }
}

/// Composition root. There is deliberately no fake backend: an unconfigured build says so.
@MainActor
struct AppDependencies {
  let session: SessionModel?

  init(bundle: Bundle = .main) {
    let configuration = BackendConfiguration(
      url: bundle.object(forInfoDictionaryKey: "NearlySupabaseURL") as? String,
      publishableKey: bundle.object(forInfoDictionaryKey: "NearlySupabasePublishableKey") as? String)
    session = configuration.map {
      let backend = SupabaseBackend($0)
      return SessionModel(auth: backend.auth, accounts: backend.accounts)
    }
  }
}

private struct BackendMissingView: View {
  var body: some View {
    StatusScreen(
      icon: "wrench.and.screwdriver", title: "Backend not configured",
      message: "Copy Config/Local.example.xcconfig to Config/Local.xcconfig and add your Supabase URL and publishable key."
    )
  }
}
