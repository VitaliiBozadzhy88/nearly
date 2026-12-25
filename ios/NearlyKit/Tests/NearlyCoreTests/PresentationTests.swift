import Foundation
import Testing

@testable import NearlyCore

@MainActor @Suite struct SessionModelTests {
  @Test func signedOutAtLaunch() async {
    let auth = FakeAuth()
    let session = SessionModel(auth: auth, accounts: FakeAccounts())
    #expect(session.phase == .launching)
    auth.emit.yield(.signedOut)
    auth.emit.finish()
    await session.observeAuth()
    #expect(session.phase == .signedOut)
  }

  @Test func signedInLoadsTheAccountOnceForRepeatedEvents() async {
    let auth = FakeAuth()
    let accounts = FakeAccounts()
    let session = SessionModel(auth: auth, accounts: accounts)
    let id = UUID()
    auth.emit.yield(.signedIn(id))
    auth.emit.yield(.signedIn(id))
    auth.emit.finish()
    await session.observeAuth()
    #expect(session.phase == .account(.profileRequired))
    #expect(accounts.loads == 1)
  }

  @Test func offlineCanBeRetried() async {
    let (session, _, accounts) = await makeSession(.profileRequired)
    accounts.state = .failure(.offline)
    await session.reload()
    #expect(session.phase == .failed(.offline))
    accounts.state = .success(.complete(sampleProfile()))
    await session.retry()
    #expect(session.phase == .account(.complete(sampleProfile())))
  }

  @Test func refreshKeepsTheScreenWhenOffline() async {
    let (session, _, accounts) = await makeSession(.complete(sampleProfile()))
    accounts.state = .failure(.offline)
    #expect(await session.refresh() == .offline)
    #expect(session.phase == .account(.complete(sampleProfile())))
    accounts.state = .success(.suspended)
    #expect(await session.refresh() == nil)
    #expect(session.phase == .account(.suspended))
  }

  @Test func expiredSessionReturnsToSignIn() async {
    let (session, auth, accounts) = await makeSession(.profileRequired)
    accounts.state = .failure(.sessionExpired)
    await session.reload()
    #expect(session.phase == .signedOut)
    #expect(auth.signOuts == 1)
  }

  @Test func deletingTheAccountSignsOutAndIgnoresLateResults() async throws {
    let (session, auth, accounts) = await makeSession(.complete(sampleProfile()))
    try await session.deleteAccount()
    #expect(accounts.deleted == 1)
    #expect(auth.signOuts == 1)
    session.apply(.profileRequired)
    #expect(session.phase == .signedOut)
  }
}

@MainActor @Suite struct SignInModelTests {
  @Test func requiresAdultConfirmation() async {
    let auth = FakeAuth()
    let model = SignInModel(auth: auth)
    model.email = "a@b.dk"
    await model.sendCode()
    #expect(auth.sentTo.isEmpty)
    await model.signInWithApple(idToken: "t", rawNonce: "n")
    #expect(model.error == nil)
    model.confirmsAdult = true
    await model.sendCode()
    #expect(auth.sentTo == ["a@b.dk"])
  }

  @Test func codeFlowWithResendCooldown() async {
    let auth = FakeAuth()
    let clock = TestClock(utc(2026, 12, 25))
    let model = SignInModel(auth: auth, now: { clock.now })
    model.confirmsAdult = true
    model.email = " A@B.dk "
    await model.sendCode()
    #expect(model.step == .code(sentTo: "a@b.dk"))
    await model.resend()
    #expect(auth.sentTo.count == 1)
    clock.now += 60
    await model.resend()
    #expect(auth.sentTo.count == 2)
    model.setCode("12 34-56789")
    #expect(model.code == "123456")
    await model.verify()
    #expect(auth.verified == ["a@b.dk:123456"])
  }

  @Test func wrongCodeIsClearedAndReported() async {
    let auth = FakeAuth()
    let model = SignInModel(auth: auth)
    model.confirmsAdult = true
    model.email = "a@b.dk"
    await model.sendCode()
    auth.failure = .invalidCode
    model.setCode("000000")
    await model.verify()
    #expect(model.error == .invalidCode)
    #expect(model.code.isEmpty)
    #expect(!model.isWorking)
  }

  @Test(arguments: ["", "a", "a@b", "a b@c.dk", "@c.dk"])
  func rejectsImplausibleEmail(_ text: String) { #expect(!SignInModel.isPlausibleEmail(text)) }
}

@MainActor @Suite struct OnboardingTests {
  static let docs = LegalDocument.Kind.allCases.map {
    LegalDocument(kind: $0, version: "1", url: URL(string: "https://example.test")!)
  }

  @Test func consentNeedsEveryDocument() async {
    let (session, _, accounts) = await makeSession(.consentRequired(Self.docs))
    let model = ConsentModel(documents: Self.docs, session: session)
    model.set(.terms, accepted: true)
    model.set(.privacy, accepted: true)
    await model.submit()
    #expect(accounts.accepted.isEmpty)
    model.set(.communityGuidelines, accepted: true)
    await model.submit()
    #expect(accounts.accepted == [Self.docs])
    #expect(session.phase == .account(.profileRequired))
  }

  @Test func ageIsConfirmedBeforeAnythingIsSent() async {
    let (session, _, accounts) = await makeSession(.profileRequired)
    let model = ProfileEditorModel(session: session, now: { utc(2026, 12, 25) })
    model.draft = validDraft()
    await model.save()
    #expect(model.visibleIssues == [.birthDate])
    model.birthDate = BirthDate(year: 1995, month: 5, day: 5)
    await model.save()
    #expect(model.ageToConfirm == 31)
    #expect(accounts.created.isEmpty)
    accounts.mutation = .success(.complete(sampleProfile()))
    model.cancelAgeConfirmation()  // what SwiftUI does while dismissing the alert
    await model.confirmAge()
    #expect(accounts.created.count == 1)
    #expect(session.phase == .account(.complete(sampleProfile())))
  }

  @Test func confirmedMinorIsSentToTheServerWhichLocksTheAccount() async {
    let (session, _, accounts) = await makeSession(.profileRequired)
    let model = ProfileEditorModel(session: session, now: { utc(2026, 12, 25) })
    model.draft = validDraft()
    model.birthDate = BirthDate(year: 2010, month: 1, day: 1)
    await model.save()
    #expect(model.ageToConfirm == 16)
    accounts.mutation = .success(.underAge)
    await model.confirmAge()
    #expect(session.phase == .account(.underAge))
  }

  @Test func editingPrefillsAndSurfacesServerErrors() async {
    let (session, _, accounts) = await makeSession(.complete(sampleProfile()))
    let model = ProfileEditorModel(session: session)
    #expect(model.mode == .edit)
    #expect(model.draft.displayName == "Anna")
    accounts.mutation = .failure(.rateLimited)
    await model.save()
    #expect(model.error == .rateLimited)
    #expect(!model.didSave)
    accounts.mutation = .success(.complete(sampleProfile(.approved)))
    await model.save()
    #expect(model.didSave)
    #expect(accounts.updated.count == 2)
  }

  @Test func suspensionDuringEditingReplacesTheScreen() async {
    let (session, _, accounts) = await makeSession(.complete(sampleProfile()))
    let model = ProfileEditorModel(session: session)
    accounts.mutation = .failure(.accountStateChanged)
    accounts.state = .success(.suspended)
    await model.save()
    #expect(session.phase == .account(.suspended))
  }
}
