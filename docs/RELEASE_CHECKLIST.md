# Release checklist

Nothing here is done unless ticked.

- [ ] App builds and UI tests pass in Xcode 27
- [ ] Critical flows checked on a real device
- [ ] Report, block and content filtering shipped (Guideline 1.2)
- [ ] Differentiation explained in review notes (Guideline 4.3(b): dating is a saturated category)
- [ ] Account deletion revokes the Sign in with Apple token (needs an Edge Function and an Apple key)
- [ ] Account deletion removes Storage files and warns about an active subscription
- [ ] StoreKit sandbox: purchase, renewal, cancellation, refund, duplicate delivery
- [ ] App Privacy answers match `PrivacyInfo.xcprivacy`
- [ ] Location purpose string added together with Nearby, not before
- [ ] Legal texts, support address and age rating completed
- [ ] DPIA and legal review completed
- [ ] Owner approves submission
