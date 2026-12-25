import NearlyCore
import SwiftUI

struct ProfileView: View {
  let profile: MyProfile
  @Environment(SessionModel.self) private var session
  @State private var isEditing = false
  @State private var interests: [String: String] = [:]
  @State private var refreshError: AppError?

  var body: some View {
    List {
      Section {
        VStack(alignment: .leading, spacing: Spacing.s) {
          Text("\(profile.displayName), \(profile.age)").font(.title.bold()).accessibilityAddTraits(.isHeader)
          Text(profile.city).foregroundStyle(Color.nearlySecondary)
          Label(profile.intent.title, systemImage: "heart").foregroundStyle(Color.nearlySignal)
        }
        if !profile.bio.isEmpty { Text(profile.bio) }
        if !interests.isEmpty {
          Text(profile.interestIDs.compactMap { interests[$0] }.formatted(.list(type: .and)))
            .foregroundStyle(Color.nearlySecondary)
        }
      } footer: {
        Text("Your age comes from the date you entered. It has not been verified.")
      }
      Section("Status") { moderationStatus }
      Section {
        NavigationLink("Settings") { SettingsView() }
      }
      if let refreshError { ErrorLabel(message: refreshError.message) }
    }
    .scrollContentBackground(.hidden)
    .background(Color.nearlyBackground)
    .navigationTitle("Profile")
    .toolbar { Button("Edit") { isEditing = true } }
    .sheet(isPresented: $isEditing) { EditProfileView(session: session) }
    .refreshable { refreshError = await session.refresh() }
    .task {
      // Only labels are missing if this fails; pull-to-refresh and the editor report real problems.
      if let all = try? await session.accounts.interests() {
        interests = Dictionary(all.map { ($0.id, $0.label) }, uniquingKeysWith: { $1 })
      }
    }
  }

  @ViewBuilder private var moderationStatus: some View {
    switch profile.moderationStatus {
    case .pending: Label("Waiting for review", systemImage: "clock")
    case .approved: Label("Approved", systemImage: "checkmark.circle").foregroundStyle(Color.nearlySuccess)
    case .rejected:
      Label("Needs changes. Edit your profile to follow our Community Guidelines.", systemImage: "exclamationmark.circle")
        .foregroundStyle(Color.nearlyError)
    }
  }
}

struct EditProfileView: View {
  @State private var model: ProfileEditorModel
  @Environment(\.dismiss) private var dismiss

  init(session: SessionModel) {
    _model = State(initialValue: ProfileEditorModel(session: session))
  }

  var body: some View {
    NavigationStack {
      Form {
        ProfileFields(model: model)
        if let error = model.error { ErrorLabel(message: error.message) }
      }
      .scrollContentBackground(.hidden)
      .background(Color.nearlyBackground)
      .navigationTitle("Edit profile")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") { Task { await model.save() } }.disabled(model.isWorking)
        }
      }
      .interactiveDismissDisabled(model.isWorking)
      .onChange(of: model.didSave) { _, saved in if saved { dismiss() } }
    }
  }
}
