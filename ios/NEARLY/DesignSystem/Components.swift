import NearlyCore
import SwiftUI

/// Full-screen message with optional actions: errors, blocked accounts, empty states.
struct StatusScreen<Actions: View>: View {
  let icon: String
  let title: LocalizedStringKey
  let message: LocalizedStringKey
  let actions: Actions

  init(
    icon: String, title: LocalizedStringKey, message: LocalizedStringKey, @ViewBuilder actions: () -> Actions
  ) {
    self.icon = icon
    self.title = title
    self.message = message
    self.actions = actions()
  }

  var body: some View {
    ScrollView {
      VStack(spacing: Spacing.m) {
        Image(systemName: icon)
          .font(.largeTitle)
          .foregroundStyle(Color.nearlyChampagne)
          .accessibilityHidden(true)
        Text(title).font(.title2.bold()).foregroundStyle(Color.nearlyText).accessibilityAddTraits(.isHeader)
        Text(message).foregroundStyle(Color.nearlySecondary)
        actions
      }
      .multilineTextAlignment(.center)
      .padding(Spacing.l)
      .frame(maxWidth: .infinity)
    }
    .defaultScrollAnchor(.center)
    .background(Color.nearlyBackground)
  }
}

extension StatusScreen where Actions == EmptyView {
  init(icon: String, title: LocalizedStringKey, message: LocalizedStringKey) {
    self.init(icon: icon, title: title, message: message) { EmptyView() }
  }
}

struct ErrorLabel: View {
  let message: LocalizedStringKey
  var body: some View {
    Label(message, systemImage: "exclamationmark.circle")
      .font(.footnote)
      .foregroundStyle(Color.nearlyError)
  }
}

/// Primary button that shows progress without changing its size or losing its VoiceOver name.
struct ProgressButton: View {
  let title: LocalizedStringKey
  let isWorking: Bool
  let action: () async -> Void

  var body: some View {
    Button {
      Task { await action() }
    } label: {
      Text(title)
        .opacity(isWorking ? 0 : 1)
        .overlay { if isWorking { ProgressView().tint(Color.nearlyButtonLabel) } }
    }
    .buttonStyle(.nearlyPrimary)
    .accessibilityValue(isWorking ? Text("In progress") : Text(verbatim: ""))
  }
}

struct SupportLink: View {
  var body: some View {
    if let address = Bundle.main.object(forInfoDictionaryKey: "NearlySupportEmail") as? String,
      !address.isEmpty, let url = URL(string: "mailto:\(address)")
    {
      Link("Contact support", destination: url).frame(minHeight: 44)
    }
  }
}
