import NearlyCore
import SwiftUI

struct ProfileSetupView: View {
  @State private var model: ProfileEditorModel
  @State private var pickedDate = Calendar.current.date(byAdding: .year, value: -30, to: .now) ?? .now

  init(session: SessionModel) {
    _model = State(initialValue: ProfileEditorModel(session: session))
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          if model.birthDate == nil {
            Button("Choose your date of birth") { model.birthDate = BirthDate(pickedDate) }
          } else {
            DatePicker("Date of birth", selection: $pickedDate, in: ...Date.now, displayedComponents: .date)
              .onChange(of: pickedDate) { _, date in model.birthDate = BirthDate(date) }
          }
          if model.visibleIssues.contains(.birthDate) { ErrorLabel(message: ProfileIssue.birthDate.message) }
        } header: {
          Text("Date of birth")
        } footer: {
          Text("Only your age is shown to others. You can’t change this later.")
        }
        ProfileFields(model: model)
        if let error = model.error { ErrorLabel(message: error.message) }
        Section {
          ProgressButton(title: "Create profile", isWorking: model.isWorking) { await model.save() }
            .disabled(model.isWorking)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
          AccountExitButtons()
        }
      }
      .scrollContentBackground(.hidden)
      .background(Color.nearlyBackground)
      .navigationTitle("Your profile")
      .alert(
        "You are \(model.ageToConfirm ?? 0) years old. Is that right?",
        isPresented: Binding(
          get: { model.ageToConfirm != nil }, set: { if !$0 { model.cancelAgeConfirmation() } })
      ) {
        Button("Yes, that’s right") { Task { await model.confirmAge() } }
        Button("Change date", role: .cancel) { model.cancelAgeConfirmation() }
      } message: {
        Text("You can’t change your date of birth later.")
      }
    }
  }
}
