import AuthenticationServices
import CryptoKit
import NearlyCore
import SwiftUI

struct SignInView: View {
  @State private var model: SignInModel
  @State private var nonce = ""
  @FocusState private var isCodeFocused: Bool
  @Environment(\.colorScheme) private var colorScheme
  private let session: SessionModel

  init(session: SessionModel) {
    self.session = session
    _model = State(initialValue: SignInModel(auth: session.auth))
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.m) {
        switch model.step {
        case .email: emailStep
        case .code(let address): codeStep(address)
        }
        if let error = model.error { ErrorLabel(message: error.message) }
      }
      .padding(Spacing.l)
    }
    .background(Color.nearlyBackground)
    .navigationTitle("Sign in")
    .navigationBarTitleDisplayMode(.inline)
  }

  @ViewBuilder private var emailStep: some View {
    Toggle("I am 18 or older", isOn: $model.confirmsAdult)
      .font(.headline)
    Text("NEARLY is only for adults. We’ll ask for your date of birth next.")
      .font(.footnote).foregroundStyle(Color.nearlySecondary)
    SignInWithAppleButton(
      .continue, onRequest: { prepareAppleRequest($0) }, onCompletion: { finishAppleRequest($0) }
    )
      .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
      .frame(height: 50)
      .disabled(!model.confirmsAdult || model.isWorking)
      .opacity(model.confirmsAdult ? 1 : 0.4)
    Text("or use your email").font(.footnote).foregroundStyle(Color.nearlySecondary)
      .frame(maxWidth: .infinity)
    TextField("Email", text: $model.email)
      .textContentType(.emailAddress)
      .keyboardType(.emailAddress)
      .textInputAutocapitalization(.never)
      .autocorrectionDisabled()
      .submitLabel(.send)
      .onSubmit { Task { await model.sendCode() } }
      .nearlyField()
    ProgressButton(title: "Send code", isWorking: model.isWorking) { await model.sendCode() }
      .disabled(!model.canSendCode)
  }

  @ViewBuilder private func codeStep(_ address: String) -> some View {
    Text("Enter the 6-digit code we sent to \(address).").foregroundStyle(Color.nearlyText)
    TextField("Code", text: Binding(get: { model.code }, set: { model.setCode($0) }))
      .textContentType(.oneTimeCode)
      .keyboardType(.numberPad)
      .font(.title2.monospacedDigit())
      .focused($isCodeFocused)
      .nearlyField()
      .onAppear { isCodeFocused = true }
    ProgressButton(title: "Continue", isWorking: model.isWorking) { await model.verify() }
      .disabled(!model.canVerify)
    TimelineView(.periodic(from: .now, by: 1)) { context in
      let wait = model.resendWait(at: context.date)
      Button {
        Task { await model.resend() }
      } label: {
        if wait > 0 { Text("Send a new code in \(wait) s") } else { Text("Send a new code") }
      }
      .disabled(wait > 0 || model.isWorking)
      .frame(minHeight: 44)
    }
    Button("Use a different email") { model.changeEmail() }.frame(minHeight: 44)
  }

  private func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
    // Apple signs the hash; Supabase receives the raw value and compares. This stops token replay.
    nonce = UUID().uuidString + UUID().uuidString
    request.requestedScopes = [.fullName, .email]
    request.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
  }

  private func finishAppleRequest(_ result: Result<ASAuthorization, any Error>) {
    switch result {
    case .success(let authorization):
      guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
        let data = credential.identityToken, let token = String(data: data, encoding: .utf8)
      else {
        model.reportAppleFailure()
        return
      }
      // Apple sends the name only on the first authorisation.
      session.suggestedName = credential.fullName?.givenName
      let rawNonce = nonce
      Task { await model.signInWithApple(idToken: token, rawNonce: rawNonce) }
    case .failure(let error):
      if (error as? ASAuthorizationError)?.code != .canceled { model.reportAppleFailure() }
    }
  }
}

extension View {
  func nearlyField() -> some View {
    padding(Spacing.m)
      .frame(minHeight: 50)
      .background(Color.nearlySurface, in: RoundedRectangle(cornerRadius: 12))
      .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.nearlySecondary.opacity(0.4)))
  }
}
