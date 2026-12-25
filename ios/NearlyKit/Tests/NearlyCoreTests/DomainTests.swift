import Foundation
import Testing

@testable import NearlyCore

@Suite struct BirthDateTests {
  @Test func eighteenthBirthdayBoundary() {
    let now = utc(2026, 12, 25)
    #expect(BirthDate(year: 2008, month: 12, day: 25).age(at: now) == 18)
    #expect(BirthDate(year: 2008, month: 12, day: 26).age(at: now) == 17)
  }

  @Test func leapDayTurnsOlderOnFirstOfMarchLikePostgres() {
    let leap = BirthDate(year: 2008, month: 2, day: 29)
    #expect(leap.age(at: utc(2026, 2, 28)) == 17)
    #expect(leap.age(at: utc(2026, 3, 1)) == 18)
  }

  @Test func keepsThePickedDayInFarTimeZones() {
    for id in ["Pacific/Auckland", "America/Los_Angeles", "Europe/Copenhagen"] {
      var c = Calendar(identifier: .gregorian)
      c.timeZone = TimeZone(identifier: id)!
      let picked = c.date(from: DateComponents(year: 1995, month: 5, day: 5, hour: 0))!
      #expect(BirthDate(picked, calendar: c).isoString == "1995-05-05")
    }
  }

  @Test func readsGregorianDateFromOtherCalendars() {
    var buddhist = Calendar(identifier: .buddhist)
    buddhist.timeZone = TimeZone(identifier: "UTC")!
    #expect(BirthDate(utc(1995, 5, 5), calendar: buddhist).year == 1995)
  }
}

@Suite struct ProfileDraftTests {
  @Test func acceptsAValidDraft() { #expect(validDraft().issues.isEmpty) }

  @Test func emptyDraftReportsEveryRequiredField() {
    #expect(ProfileDraft().issues == [.displayName, .city, .intent, .interests])
  }

  @Test(arguments: [
    "call +45 12 34 56 78", "www.site.dk", "me@mail.com", "find me @anna.k", "HTTPS://x.y", "12345678",
  ])
  func rejectsContactDetails(_ bio: String) {
    var d = validDraft()
    d.bio = bio
    #expect(d.issues == [.bioContactInfo])
  }

  @Test(arguments: ["Born 1995, ran 42 km in 2024", "Coffee @ noon", "Fluent in 3 languages", "Люблю каву ☕️"])
  func allowsOrdinaryText(_ bio: String) {
    var d = validDraft()
    d.bio = bio
    #expect(d.issues.isEmpty)
  }

  @Test func bioLimitCountsCodePoints() {
    var d = validDraft()
    d.bio = String(repeating: "a", count: 500)
    #expect(d.issues.isEmpty)
    d.bio += "a"
    #expect(d.issues == [.bioTooLong])
  }

  @Test func normalisesWhitespace() {
    var d = validDraft()
    d.displayName = "  Anna \n  Maria "
    #expect(d.normalized.displayName == "Anna Maria")
  }

  @Test func interestSelectionIsCapped() {
    var d = ProfileDraft()
    for i in 0..<12 { d.toggleInterest("i\(i)") }
    #expect(d.interestIDs.count == 8)
    d.toggleInterest("i0")
    #expect(d.interestIDs.count == 7)
  }
}

@Suite struct PaletteTests {
  @Test func textMeetsWCAGAA() {
    let texts = [
      Palette.textPrimary, Palette.textSecondary, Palette.signal, Palette.error, Palette.success,
    ]
    for text in texts {
      for back in [Palette.background, Palette.surface] {
        #expect(ColorToken.contrast(text.light, back.light) >= 4.5)
        #expect(ColorToken.contrast(text.dark, back.dark) >= 4.5)
      }
    }
    #expect(ColorToken.contrast(Palette.buttonLabel.light, Palette.buttonFill.light) >= 4.5)
    #expect(ColorToken.contrast(Palette.buttonLabel.dark, Palette.buttonFill.dark) >= 4.5)
  }
}
