import SwiftUI

/// Debug builds only: states plainly that the feature does not exist yet.
struct NotBuiltView: View {
  let tab: AppTab

  var body: some View {
    StatusScreen(icon: tab.icon, title: "Not built yet", message: "This tab is part of the plan but has no functionality in this development build.")
      .navigationTitle(tab.title)
  }
}
