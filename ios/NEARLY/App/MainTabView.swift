import NearlyCore
import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
  case discover, nearby, signals, chat, profile
  var id: String { rawValue }

  /// Unfinished tabs never reach a Release build.
  static var visible: [AppTab] {
    #if DEBUG
      allCases
    #else
      allCases.filter(\.isBuilt)
    #endif
  }

  var isBuilt: Bool { self == .profile }

  var title: LocalizedStringKey {
    switch self {
    case .discover: "Discover"
    case .nearby: "Nearby"
    case .signals: "Signals"
    case .chat: "Chat"
    case .profile: "Profile"
    }
  }

  var icon: String {
    switch self {
    case .discover: "safari"
    case .nearby: "location"
    case .signals: "sparkles"
    case .chat: "message"
    case .profile: "person"
    }
  }
}

struct MainTabView: View {
  let profile: MyProfile
  @State private var selection: AppTab = .profile

  var body: some View {
    TabView(selection: $selection) {
      ForEach(AppTab.visible) { tab in
        NavigationStack { screen(tab) }
          .tabItem { Label(tab.title, systemImage: tab.icon) }
          .tag(tab)
      }
    }
  }

  @ViewBuilder private func screen(_ tab: AppTab) -> some View {
    switch tab {
    case .profile: ProfileView(profile: profile)
    default: NotBuiltView(tab: tab)
    }
  }
}
