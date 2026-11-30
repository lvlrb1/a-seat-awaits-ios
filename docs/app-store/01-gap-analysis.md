# Gap analysis: website vs. iOS app

Compiled 2026-11-27 from the production web branch (`origin/main`, snapshot read file by file; full inventory in [research/web-inventory.md](research/web-inventory.md)), the live public site and sample editor, the iOS source, and the production and staging databases.

## A correction to the brief first

The brief describes an iOS app that was never submitted and has not been touched since it was built. That is not what is in the repository. The app is native SwiftUI at version 1.0 build 8, was last changed in September 2026, has been through App Review twice (rejected in July 2026 for a dead login tap and metadata issues, both since fixed), and already had StoreKit purchases, in-app account deletion, a privacy manifest and Dynamic Type. So this pass was a modernization and audit of a fairly current app, not a rebuild. The work below is what was actually missing.

## What the iOS app is

| | |
|---|---|
| Architecture | Native SwiftUI, SwiftUI App lifecycle, `@Observable` stores. Not a web wrapper (no `WKWebView` anywhere). |
| Backend access | Talks to Supabase directly (GoTrue auth, PostgREST with RLS, Edge Functions). It cannot use the website's Nuxt API, which is cookie-session only. |
| Dependencies | One: `posthog-ios` (now pinned at 3.98.2). Networking, Keychain, StoreKit 2 and PDF rendering are first-party code. |
| Targets | iPhone and iPad, iOS 18.0 minimum, built with Xcode 27.2 and the iOS 27.2 SDK. |
| Environments | Debug = staging Supabase, Release = production. Only the public anon key ships. |

## Feature comparison

"Before" is build 8. "Now" is this branch.

| Area | Website | iOS before | iOS now |
|---|---|---|---|
| Sign in | Email and password only | Same | Same |
| First-run sample | A sample wedding that lives in the browser, copied into the first real event | A sample event row provisioned once per account (30-guest cap) | Same, now badged "Sample" on the dashboard |
| Events dashboard | Cards with Edit and Delete | Search, sort, progress rings, swipe to delete with undo | Same, plus a two-column grid on wide displays |
| Edit event name, date, venue | Yes | **No** | **No** (see "Still missing") |
| Guests | Name, group, dietary, notes, table | Same, plus email | Same, plus the partner link the website stores |
| Guest import | Paid: AI wizard for CSV and Excel. Others: paste names | Paste, CSV and Excel with AI, on-device parser as fallback | Same, behind an explicit AI data-sharing permission |
| Seat a guest | Drag from the sidebar onto a table | Tap flows ("Seat on Plan", detail sheet) | Tap flows everywhere, plus **drag from the list onto a table** when both are on screen |
| Auto-seat ("Seat the remaining N") | Yes | **No** | **Yes**, a port of the same algorithm |
| Tables | Seven presets plus custom, rotation | Same presets, custom, rotation | Same |
| Floor plan | Rooms, decor shapes, grid, snapping, guides, templates, AI import | Same, plus five built-in starter layouts | Same |
| Guest list beside the floor plan | Yes (three-column editor) | No, one tab at a time | **Yes** on the iPhone Duo's inner display and iPad |
| 3D preview | Yes | No | No (deliberately, see the work list) |
| Exports | Guest list as Excel or PDF, floor plan PDF, QR PNG, printable QR welcome sign, Canva hand-off | Guest list CSV, floor plan PDF, QR PNG | Same |
| Guest QR page | Hosted lookup page, tablemates opt-in, scan activity log | In-app Find Your Table, share QR and link | Same, plus the **tablemates opt-in** |
| Collaboration | Invites, viewer and editor roles, live cursors and presence | Invites, roles, manage access. No live sync | Same. Invite links now go through the server-enforced function the website uses |
| Purchases | Stripe: Starter $9.99, Standard $19.99, Premium $39.99 passes, Pro $49/month or $490/year | The same products through StoreKit 2, with Restore. Stripe customers keep access and see no purchase UI | Same |
| Account | Name and email read-only, delete account | Edit profile, email, password, sessions, data export, delete account | Same, plus analytics and AI sharing switches |
| Analytics | PostHog, off until the cookie banner is accepted, choice saved to the account | PostHog on for everyone, with email and name | Off until opted in, **same account-level choice as the website**, website's event names |
| Dark mode, Dynamic Type, VoiceOver | Dark mode | All three (text capped at the first accessibility size) | Same |

## Things that were broken or out of date on iOS

1. **Analytics ignored the user's consent.** The website stopped tracking people who declined its banner and stored the choice in `users.analytics_consent`. The iOS app kept sending every signed-in user's activity to PostHog with their email. Fixed.
2. **No permission step before sending data to third-party AI.** App Review guideline 5.1.2(i) (in force since November 2025) requires disclosure and explicit permission. Both AI imports sent the guest list or floor plan straight to the server-side model. Fixed.
3. **The Data & Privacy screen's own source said the app has no analytics SDK**, and offered no way to turn analytics off. Fixed.
4. **The workspace's Guests / Tables / More control grew to a third of the screen** on the iPhone Duo's inner display (and any tall regular-width layout). Fixed.
5. **Header bands stopped short of the Duo's side-mounted system bar** on the dashboard, Account and Find Your Table. Fixed.
6. **"No tables yet" and zoom controls flashed while an event was still loading.** Fixed.
7. **Invite links skipped the server-side collaborator cap** the website moved into a database function in August. Fixed.
8. **The privacy manifest declared Crash Data (not collected) and omitted Contacts, Photos and Purchase History.** Fixed.
9. **PostHog was unpinned** (`from 3.0.0`, no lockfile committed), so any archive could pull a different SDK. Fixed.
10. **A white flash at launch** before the plum splash. Fixed.
11. **The README** still describes Sign in with Apple and web-only billing, both long gone. Updated.
12. **The QR share sheet offers "Save Image"** but the app had no Photos purpose string, so choosing it would have terminated the app. Fixed.

## Problems found outside the iOS app

These affect the website or the shared backend. None was changed in production.

| Finding | Impact | Status |
|---|---|---|
| Any signed-in user could edit `legacy_free`, `is_owner`, `subscription_tier` and `subscription_status` on their own `users` row through the public API | A user could grant themselves free event creation | **Fixed on production 2026-11-27**, with your approval: a trigger now refuses those changes from end-user sessions. Verified on staging and production |
| `stripe_customer_id` on the same row is still user-writable, because the website's checkout, billing portal and pass purchase save it with the signed-in user's own session | Someone who knew another customer's Stripe id could open that customer's billing portal | **Closed on staging 2026-11-30, still open on production.** The website change is live on both. The extra guard line is applied to staging and verified there (a user session can no longer set or clear the id; the service role still can). Production needs the same migration |
| The App Review demo account (`ios-reviewer@aseatawaits.com`) has **no events** in production | A reviewer would have landed on an empty dashboard and a paywall | Fixed: seeded on production 2026-11-27 with your approval |
| Deleting an account from iOS does not cancel a Stripe subscription (the screen warns the user instead) | A web subscriber could keep being billed after deleting their account in the app | Not changed. Recommend cancelling in the `account-delete` function |
| The iOS verification email links to `/auth/confirm`, which only exists as a universal link | Opening that email on a computer shows a 404 | Not changed. Needs a small web page |
| The ChatGPT app's "manage plan" link points to `/pricing`, which 404s (the page is `/subscription`) | Dead link | Not changed |
| The web privacy policy promises a 30-day deletion grace period, but deletion is immediate | Policy and behaviour disagree | Not changed. Legal wording |
| `event_invitations` still has a permissive INSERT policy, so the collaborator cap can be bypassed by calling the API directly | Plan limit not fully enforced | Not changed. Drop the policy once nothing depends on it |

## Still missing on iOS after this pass

| Gap | Why it was left |
|---|---|
| Editing an event's name, date or venue | Real gap, small to build, top of the next list. Not needed for review |
| Live multi-user sync (cursors, presence) | Large. The app reloads on pull-to-refresh. Note the "LIVE" badge on the floor plan shows who is editing, not a live connection; consider renaming it |
| Printable QR welcome sign and Canva hand-off | Medium. The QR image and link can be shared today |
| Guest list as Excel or PDF | CSV covers the need on a phone |
| 3D preview | Large, low value on a phone |
| Guest QR scan activity log | Small, low value |
| Restoring a deleted sample event | Needs an Edge Function change |
