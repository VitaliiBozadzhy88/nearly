# Implementation status

Updated 2026-12-25. `Tested` means an automated test was run and passed.

| Area | Not started | In progress | Implemented | Tested | Configured | Deployed |
|---|:-:|:-:|:-:|:-:|:-:|:-:|
| **Slice 1** Accounts, consent, profile: database + RLS | | | x | x (61 pgTAP assertions, Supabase image in CI) | | |
| Slice 1 domain, screen models, error mapping (`NearlyKit`) | | | x | x (34 tests, Linux and macOS) | | |
| Slice 1 Supabase SDK calls | | | x | compiled; payload contract tested; no live server run | | |
| Slice 1 SwiftUI screens and Xcode project | | | x | x (Release build; UI smoke test with accessibility audit of Welcome, iPhone simulator) | | |
| Email code / Sign in with Apple | | | x | model logic only | | |
| Account deletion | | | x | x (database); Apple token revocation missing | | |
| CI workflow (GitHub Actions, `macos-26`) | | | x | x | x | |
| Screen designs v2 (dreams, jar, thank-you, kindnesses), 87 screens | | | x | awaiting owner approval | | |
| **Slice 2** Photos, Storage policies, photo review | x | | | | | |
| **Slice 3** Discover, block, report | x | | | | | |
| **Slice 4** Wink, accept/decline, match, chat | x | | | | | |
| **Slice 5** Nearby Now (PostGIS, TTL) | x | | | | | |
| **Slice 6** StoreKit 2, credits, Hello/Rose, Premium | x | | | | | |
| **Slice 7** Moderation tool, notifications, data export | x | | | | | |
| **Slice 8** TestFlight, App Store | x | | | | | |

> Product direction changed on 2026-12-25: see `CONCEPT.md`. Slices 2 to 6 will be re-cut after the owner approves it.

## Done criteria per slice
Server rule + RLS negative tests, unit tests, compiled app, UI states (loading, empty, error, retry), documents updated.

## Known gaps
- Nobody can approve a profile yet, so every profile stays "Waiting for review" (slice 2/7).
- The contact-info filter catches links, emails, handles and phone numbers. There is no offensive-language filter yet (needed for Guideline 1.2).
- The birth-date lock is per account (ADR 0003).
- Screens after sign-in have been compiled but not exercised: no test signs in against a live server yet.
- Nothing has run on a real device.

## Risks
1. Guideline 4.3(b): new dating apps need a clearly different experience. Nearby consent flow is the argument; build it before spending on marketing.
2. GDPR special-category data (ADR 0005) blocks preference filtering.
3. Moderation is an ongoing human cost that the USD 5,000 budget does not cover.
