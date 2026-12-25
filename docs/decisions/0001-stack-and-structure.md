# 0001 Stack and structure
Date: 2026-12-25. Status: accepted.

- iOS 17.0+, Swift 6 language mode, SwiftUI with Observation. iOS 17 gives `@Observable`; nothing in the MVP needs newer APIs.
- Everything except SwiftUI lives in the `NearlyKit` package, so it builds and is tested without Xcode.
- Only dependency: `supabase-swift`, pinned to 2.56.0 (MIT). 3.x is alpha. Alternative, a hand-written REST/auth client, would mean owning token refresh and Keychain code.
- `NEARLY.xcodeproj` is generated from `project.yml` and committed; XcodeGen is needed only when targets or settings change.
- App Store uploads currently need the iOS 26 SDK; Apple has announced the iOS 27 SDK as the minimum from April 2027. Build with Xcode 27.
