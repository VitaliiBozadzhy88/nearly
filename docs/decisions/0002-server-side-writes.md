# 0002 Server-side writes
Date: 2026-12-25. Status: accepted.

- Clients have no INSERT/UPDATE/DELETE grant on any table. Writes go through RPCs.
- `public.*` RPCs are SECURITY INVOKER wrappers; SECURITY DEFINER bodies sit in the unexposed `private` schema with an empty `search_path`.
- Transactional rules use SQL functions, because one call is one transaction. Edge Functions are reserved for work that needs an external service or a secret (Apple, push).
- The server returns the account `step`; the client never derives it.
- Grants are explicit in every migration. Supabase stopped auto-granting new tables in 2026, and we do not rely on either behaviour.
