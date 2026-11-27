# A Seat Awaits — iOS

Native SwiftUI app for the **A Seat Awaits** seating-chart & guest-list product.
It connects directly to the same Supabase backend the web app uses (GoTrue auth
+ PostgREST data, protected by row-level security), so no server secrets ship in
the app — only the public anon key.

## Requirements

- **Xcode 27.2** with the iOS 27.2 SDK (`/Applications/Xcode.app`).
- An iOS 27.2 simulator. The *iPhone Duo* simulator needs the 27.1 runtime or
  later (`xcodebuild -downloadPlatform iOS`).
- Deployment target: iOS 18.0. iPhone and iPad.

## Configuration (required before first run)

The app has two environments selected by the build configuration:

| Scheme | Config | Environment | Bundle id | Supabase |
| --- | --- | --- | --- | --- |
| **A Seat Awaits Dev** | Debug | Development | `heartlineeventsolutionsllc.A-Seat-Awaits.dev` | staging project |
| **A Seat Awaits** | Release | Production | `heartlineeventsolutionsllc.A-Seat-Awaits` | production project |

Per-environment config lives in the top-level `Config/` folder (outside the
app's synchronized source folder) and is **git-ignored**. Copy each template
and fill in real values:

```bash
cp Config/Secrets.Development.example.plist Config/Secrets.Development.plist
cp Config/Secrets.Production.example.plist  Config/Secrets.Production.plist
```

Set in each file:

- `SUPABASE_URL` – the environment's Supabase project URL (`https://<ref>.supabase.co`)
- `SUPABASE_ANON_KEY` – the project's **public** anon key (never the service key)
- `PUBLIC_SITE_URL` – origin for guest-facing share links (staging for dev, `https://aseatawaits.com` for prod)

At build time the **Embed Environment Secrets** build phase copies the file
named by the active configuration's `SECRETS_FILE` setting
(`Config/Development.xcconfig` / `Config/Production.xcconfig`) into the app
bundle as `Secrets.plist`, which `AppConfig` reads at runtime. If the required
file is missing the build **fails** with a clear message — a Release build never
falls back to development values.

The anon key is a public client credential; row-level security (RLS) is the
security boundary. Never put a service-role key, Stripe secret, or any server
credential in these files.

### StoreKit backend configuration

The Dev scheme uses `Config/Products.storekit`, so its transactions have the
`Xcode` environment and the development bundle id. Configure the **staging
Supabase project only** with:

```text
APPLE_BUNDLE_ID=heartlineeventsolutionsllc.A-Seat-Awaits.dev
APPLE_ACCEPT_ENVIRONMENTS=Sandbox,Xcode
```

Locally generated Xcode transactions aren't signed by the App Store, so this
staging-only path skips signature verification. Never enable `Xcode` in
production. Production should use the release bundle id, its numeric App Store
app id in `APPLE_APP_APPLE_ID`, and:

```text
APPLE_ACCEPT_ENVIRONMENTS=Production,Sandbox
```

After changing these values, redeploy `apple-pass-sync`, `apple-iap-sync`, and
`apple-webhook` to the matching Supabase project.

## Open & run

```bash
open "A Seat Awaits.xcodeproj"   # opens in the default Xcode — use Xcode 27
```

In Xcode: select the **A Seat Awaits Dev** scheme (staging) and an **iOS 27.2**
simulator and press **⌘R**. Run tests with **⌘U**. Archive with the
**A Seat Awaits** scheme (production).

From the command line:

```bash
xcodebuild -project "A Seat Awaits.xcodeproj" -scheme "A Seat Awaits Dev" \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' test
```

A development build can also be started signed in and on a named screen, for
layout checks and screenshots (see `Services/DebugLaunch.swift`; it is compiled
out of Release).

## Architecture

| Layer | Files |
|---|---|
| Config | `Config/AppConfig.swift` (loads `Secrets.plist`) |
| Networking | `Networking/SupabaseClient.swift` (actor: GoTrue auth + PostgREST over URLSession), `KeychainStore`, `SupabaseError` |
| Models | `Models/` — `Event`, `Guest`, `SeatingTable`, `GuestGroup`, `AuthSession`, `UserProfile` |
| Business logic | `Models/SeatingLogic.swift` — filtering, sorting, stats, capacity (unit-tested) |
| State / services | `Services/` — `AppState`, `EventStore`, `SeatingStore` (`@Observable`, `@MainActor`) |
| UI | `Features/` — Auth (splash + sign up/in), Events, Seating (Guests/Tables workspace, floor plan), Find Your Table, Account |
| Theme | `Theme/Theme.swift` — brand palette (`#43204f`), hero/orb background, cards |

### Notes

- **Sign-in** is email and password only. Sign in with Apple was removed in
  July 2026; guideline 4.8 only requires it alongside another third-party login.
- **Purchases** use StoreKit 2 (Event Pass consumables and the Pro
  subscription). Purchases made on the website through Stripe are honored, and
  the app never links to web checkout.
- **Layout** adapts by size class, size and the fold, never by device model.
  `Models/WorkspaceLayout.swift` decides how the event workspace arranges the
  guest list and floor plan (tabs, side by side, stacked, split on the iPhone
  Duo's fold).
- **Privacy:** analytics are off until the account opts in (the same choice the
  website records in `users.analytics_consent`), and AI import asks permission
  before sending anything to third-party AI.
- **App Store submission** materials are in `docs/app-store/`.
