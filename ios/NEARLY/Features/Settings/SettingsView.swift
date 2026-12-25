import NearlyCore
import SwiftUI

struct SettingsView: View {
  @Environment(SessionModel.self) private var session
  @State private var documents: [LegalDocument] = []
  @State private var documentsError: AppError?

  var body: some View {
    List {
      Section("Legal and support") {
        ForEach(documents) { document in
          Link(destination: document.url) { Text(document.kind.title) }
        }
        if let documentsError {
          ErrorLabel(message: documentsError.message)
          Button("Try again") { Task { await load() } }
        }
        SupportLink()
      }
      Section("Account") { AccountExitButtons() }
    }
    .scrollContentBackground(.hidden)
    .background(Color.nearlyBackground)
    .navigationTitle("Settings")
    .task { await load() }
  }

  private func load() async {
    documentsError = nil
    do { documents = try await session.accounts.legalDocuments() } catch {
      documentsError = await session.handle(error)
    }
  }
}

struct SignOutButton: View {
  @Environment(SessionModel.self) private var session
  @State private var error: AppError?

  var body: some View {
    Button("Sign out") {
      Task {
        do { try await session.signOut() } catch { self.error = await session.handle(error) }
      }
    }
    .frame(minHeight: 44)
    if let error { ErrorLabel(message: error.message) }
  }
}

/// Every signed-in state offers sign-out and in-app deletion, including blocked accounts.
struct AccountExitButtons: View {
  @Environment(SessionModel.self) private var session
  @State private var isConfirming = false
  @State private var isDeleting = false
  @State private var error: AppError?

  var body: some View {
    SignOutButton()
    Button("Delete account", role: .destructive) { isConfirming = true }
      .disabled(isDeleting)
      .frame(minHeight: 44)
      .confirmationDialog("Delete your account?", isPresented: $isConfirming, titleVisibility: .visible) {
        Button("Delete permanently", role: .destructive) { delete() }
      } message: {
        Text("Your profile and all your data are deleted right away. This can’t be undone.")
      }
    if let error { ErrorLabel(message: error.message) }
  }

  private func delete() {
    isDeleting = true
    error = nil
    Task {
      do { try await session.deleteAccount() } catch { self.error = await session.handle(error) }
      isDeleting = false
    }
  }
}
