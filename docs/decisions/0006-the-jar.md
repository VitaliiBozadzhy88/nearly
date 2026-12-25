# 0006 The jar: money gifts between members
Date: 2026-12-25. Status: product decision accepted by the owner; launch conditions open. Overrides rule 13 of `CLAUDE.md` (no money between members) for gifts into a jar only.

## Decision
Members may give money to another member's dream. NEARLY never holds the money: a licensed payment institution does, checks the receiver's identity and pays out.

## Why not simply connect a card processor
Stripe does not support personal or peer-to-peer money transmission.
Mangopay and Lemonway offer payment services for crowdfunding and group collections in Europe. Neither has been contacted; terms, prices and acceptance of our case are unknown.

## Conditions before any real payment
1. Contract with a licensed payment partner, including identity checks, refunds and payouts.
2. Danish legal advice: a public collection normally needs a permit from Indsamlingsnaevnet before it starts (fee DKK 1,200, valid up to one year). Collections among people who know the collector can be exempt. Open question: can the permit step be part of opening a jar, or can jars be limited to people who know each other?
3. Tax wording: collected money for a private purpose has been ruled taxable income for the receiver in Denmark.
4. App Store: person-to-person gifts may skip in-app purchase only if optional and 100% reaches the receiver, and not tied to digital content or services (Guideline 3.2.1(vii)). So: no fee taken from gifts, and nothing in the app is unlocked by giving money. Who pays the processing cost must be settled with the partner.
5. Refund and dispute process, limits per gift and per month, monitoring for fraud.

## Consequence for the facet
A money gift cuts a facet like any other help. App Review could read this as a digital reward. If it does, facets for money gifts become a thank-you from the receiver instead of automatic.

## Build order
Jar without payments (purpose, price, self-reported savings) ships in release 1. The payment part is built behind a server-side flag, against the partner's sandbox.
