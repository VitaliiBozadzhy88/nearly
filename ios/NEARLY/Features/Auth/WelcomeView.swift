import NearlyCore
import SwiftUI

struct WelcomeView: View {
  @Environment(SessionModel.self) private var session

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: Spacing.l) {
          Text(verbatim: "NEARLY")
            .font(.headline).kerning(4).foregroundStyle(Color.nearlySecondary)
          Text("Closer than you think.")
            .font(.largeTitle.bold()).foregroundStyle(Color.nearlyText).accessibilityAddTraits(.isHeader)
          Text("Meet people in the moment. Connect with intention.")
            .font(.title3).foregroundStyle(Color.nearlySecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.l)
        .padding(.top, Spacing.xl)
      }
      .background(Color.nearlyBackground)
      .safeAreaInset(edge: .bottom) {
        NavigationLink("Get started") { SignInView(session: session) }
          .buttonStyle(.nearlyPrimary)
          .padding(Spacing.l)
          .background(Color.nearlyBackground)
      }
    }
  }
}
