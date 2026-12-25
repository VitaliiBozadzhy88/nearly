# 0004 Consent fails closed
Date: 2026-12-25. Status: accepted.

- Consent is stored per document and version. The client sends the versions it displayed; outdated versions are rejected.
- With no published documents, onboarding stops at `legal_unavailable`. Production cannot accept members before legal texts exist.
- Publishing a new version sends every member through consent again.
