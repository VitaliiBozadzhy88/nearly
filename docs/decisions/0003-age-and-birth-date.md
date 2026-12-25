# 0003 Age gate and birth date
Date: 2026-12-25. Status: accepted; needs legal review.

- Date of birth is self-declared. The UI says it is not verified, and no "verified" label exists.
- The exact date is stored in `profiles_private` with no client read access. Only the derived age leaves the server.
- It cannot be edited, so the person confirms the resulting age before it is sent.
- A confirmed date under 18 locks the account and the date is not stored. The lock can be bypassed with a new account; closing that needs a verification provider or a device-level age signal.
- "Today" is the UTC day on both client and server.
- Open question: replace the stored date with birth year/month after legal review.
