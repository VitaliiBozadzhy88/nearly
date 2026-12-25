import NearlyCore
import SwiftUI

/// Form sections shared by profile setup and editing.
struct ProfileFields: View {
  @Bindable var model: ProfileEditorModel

  var body: some View {
    Section("About you") {
      TextField("First name", text: $model.draft.displayName).textContentType(.givenName)
      issue(.displayName)
      TextField("City or area", text: $model.draft.city).textContentType(.addressCity)
      issue(.city)
    }
    Section {
      Picker("Looking for", selection: $model.draft.intent) {
        Text("Choose").tag(RelationshipIntent?.none)
        ForEach(RelationshipIntent.allCases) { Text($0.title).tag(RelationshipIntent?.some($0)) }
      }
      issue(.intent)
    }
    Section {
      TextField("What should people know about you?", text: $model.draft.bio, axis: .vertical).lineLimit(4...10)
      issue(.bioTooLong)
      issue(.bioContactInfo)
    } header: {
      Text("Bio (optional)")
    } footer: {
      Text("\(model.draft.bio.unicodeScalars.count) of \(ProfileDraft.bioLimit) characters")
    }
    Section {
      interests
      issue(.interests)
    } header: {
      Text("Interests")
    } footer: {
      Text("\(model.draft.interestIDs.count) chosen. Pick 3 to 8.")
    }
    .task { await model.loadInterests() }
  }

  @ViewBuilder private var interests: some View {
    switch model.interests {
    case .loading:
      ProgressView().frame(maxWidth: .infinity)
    case .failed(let error):
      ErrorLabel(message: error.message)
      Button("Try again") { Task { await model.loadInterests() } }
    case .loaded(let all):
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: Spacing.s)], spacing: Spacing.s) {
        ForEach(all) { interest in
          let isSelected = model.draft.interestIDs.contains(interest.id)
          let isFull = model.draft.interestIDs.count >= ProfileDraft.interestCount.upperBound
          Button {
            model.draft.toggleInterest(interest.id)
          } label: {
            Label(interest.label, systemImage: isSelected ? "checkmark.circle.fill" : "circle")
              .font(.subheadline)
              .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
          }
          .buttonStyle(.borderless)
          .disabled(isFull && !isSelected)
          .accessibilityLabel(Text(interest.label))
          .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
      }
    }
  }

  @ViewBuilder private func issue(_ issue: ProfileIssue) -> some View {
    if model.visibleIssues.contains(issue) { ErrorLabel(message: issue.message) }
  }
}
