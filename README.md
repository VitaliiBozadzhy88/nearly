# NEARLY

Premium dating app for adults (18+). iOS (SwiftUI) + Supabase. *Closer than you think.*

Status: `docs/IMPLEMENTATION_STATUS.md`. Agent rules (`CLAUDE.md`) and product scope (`docs/PROJECT_CONTEXT.md`) come from the NEARLY Agent Kit; copy them from the kit into the repository.

## Layout

| Path | Contents |
|---|---|
| `ios/NearlyKit` | Swift package: domain, screen models, Supabase layer, unit tests. No SwiftUI. |
| `ios/NEARLY` | SwiftUI app |
| `ios/project.yml` | Source of `NEARLY.xcodeproj` (XcodeGen 2.49.1). The project is committed. |
| `supabase` | Migrations, local config, pgTAP tests |
| `scripts` | Test entry points |

## Run locally (Mac with Xcode and Docker)

```sh
npx supabase@3.8.0 start          # prints the publishable key
cp ios/Config/Local.example.xcconfig ios/Config/Local.xcconfig   # paste the key
open ios/NEARLY.xcodeproj
```

Sign-in codes sent locally appear at http://127.0.0.1:54324.

## Test

```sh
npx supabase@3.8.0 test db   # database, with Docker
scripts/test_db.sh           # database, plain PostgreSQL 17 + pgTAP, no Docker
scripts/test_kit.sh          # Swift unit tests
scripts/test_app.sh          # app build + UI smoke test (needs Xcode)
```
