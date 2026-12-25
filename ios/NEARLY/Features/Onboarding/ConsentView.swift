import NearlyCore
import SwiftUI

struct ConsentView: View {
  @State private var model: ConsentModel

  init(documents: [LegalDocument], session: SessionModel) {
    _model = State(initialValue: ConsentModel(documents: documents, session: session))
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          ForEach(model.documents) { document in
            VStack(alignment: .leading) {
              Toggle(
                isOn: Binding(
                  get: { model.accepted.contains(document.kind) },
                  set: { model.set(document.kind, accepted: $0) })
              ) { Text(document.kind.title) }
              Link("Read", destination: document.url)
                .frame(minHeight: 44)
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Read \(Text(document.kind.title))"))
            }
          }
        } footer: {
          Text("Please read and accept each one to continue.")
        }
        if let error = model.error { ErrorLabel(message: error.message) }
        Section {
          ProgressButton(title: "Accept and continue", isWorking: model.isWorking) { await model.submit() }
            .disabled(!model.canContinue)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
          AccountExitButtons()
        }
      }
      .scrollContentBackground(.hidden)
      .background(Color.nearlyBackground)
      .navigationTitle("Before you start")
    }
  }
}
