# A Seat Awaits website: feature and system inventory (production snapshot)

Survey date: 2026-11-27. Source: the extracted production-branch snapshot at `scratchpad/web-main` (no `.git`, no `node_modules`). Every path below is relative to that snapshot root. Nothing was built, run, or queried; no database, Stripe, PostHog, or Resend access was used. Statements about live behaviour are therefore read from source, and anything that depends on live database state or on library internals is marked as inferred or unverified where it matters.

Stack as found (`package.json`, `AGENTS.md`): Nuxt `^4.5.2` (not Nuxt 3), Vue 3, TypeScript, Tailwind 4, Pinia, Konva (`vue-konva`), three.js `^0.160`, `@nuxtjs/supabase` `^2.0.10`, Stripe `^20`, Resend, `posthog-js`, Vercel AI SDK `ai ^6` through the Vercel AI Gateway, `@modelcontextprotocol/sdk`, pdfkit, exceljs, Upstash Redis. Node >= 22.19. `dev` deploys to staging, `main` to production.

## Contents

1. Routes, pages, layouts, and access control
2. The event editor (2A guests, seating, exports, sharing, sample event; 2B tables and floor plan)
3. Data model (Supabase)
4. Pricing and entitlements
5. Analytics
6. Emails and notifications
7. The ChatGPT app / MCP server
8. Design language
9. iOS, Apple, and what a native client can call
10. Recent changes

## Headline findings for the gap analysis

Each item is expanded, with citations, in the section named.

1. **No chair-level seating on this branch.** Seating is `guests.table_id` only. There is no `seat_index` column, no `assigned_seating` switch, no "Assign seats" mode, and no `show_seat_numbers`, in schema, types, or UI (repo-wide grep; sections 2A.4, 2B.2, 3.9, 10.2). The canvas fills the first N chair dots without names.
2. **Thinner guest model than the schema suggests.** The web form edits one `name` field, group, dietary text, notes, and table. `party_size`, `partner_id`, and `tags` exist in the database (added for iOS in June 2026) but have no web UI; `partner_id` is read only by auto-seat. No RSVP, meal choice, phone, email, or children fields (2A.1, 3.9).
3. **Default view is Floor Plan**, stored in a global cookie `event-view-mode` (`floorplan` or `table`, labelled "List"). Below 768 px the editor becomes a Guests/Tables two-tab UI with the canvas behind "View floor plan" (2A.5).
4. **Pricing: three one-time Event Passes and one subscription.** Starter $9.99 / 50 guests, Standard $19.99 / 150 guests + AI import, Premium $39.99 / 500 guests + 2 collaborators, Pro (internal id `elite`) $49/month or $490/year, 100 events, 1,000 guests, 5 collaborators. No trial, no free plan for new users; only `users.legacy_free` accounts keep a 1-event, 25-guest allowance. Pass upgrades charge the list-price difference (section 4).
5. **Most caps are enforced only in Nuxt API handlers.** The database enforces event-creation entitlement, the 30-guest sample cap, collaborator caps, and RPC-only invitations. Pass and plan guest caps on real events and subscriber event counts are not database-enforced, which matters for a client that writes to Supabase directly (3.4, 4.3, 9.2).
6. **Export is effectively ungated.** `exportPrint` is true on every tier including `free` (4.1). Exports are guest list XLSX and PDF, floor plan PDF (A4), QR PNG, and a QR welcome sign PDF (12 templates, 6 sizes, 6 colors) with "Edit in Canva". No place cards, escort cards, or CSV export (2A.7, 2B.10).
7. **Auth is email and password only.** No Google, Apple, or magic-link sign-in. The web gates on its own `users.email_verified_at` flag (1.4).
8. **The sample is browser-local on the web.** The web no longer provisions a DB sample event; signed-in web users get a `localStorage` sample at `/events/sample` that can be copied into their first real event. Only the iOS Edge Function still creates `events.is_sample` rows (2A.11).
9. **Almost every Nuxt endpoint is cookie-session only.** The single Bearer fallback is `POST /api/onboarding/check`. Exports, billing, sharing, import, account deletion, and data export are not reachable with a bare Supabase JWT. Eight Supabase Edge Functions are the Bearer surface built for iOS (9.2, 9.3).
10. **Analytics: 42 emitted event names** through PostHog (key env `NUXT_PUBLIC_POSTHOG_KEY`, host `/ingest` proxied to `https://us.i.posthog.com`), opt-in behind the cookie banner, `distinct_id` = Supabase user id. A database trigger posts `real_event_created` / `sample_event_provisioned` for any client's inserts when `users.analytics_consent` is true (section 5).
11. **Apple support in the web repo is schema and legal text only.** `event_passes.provider` / `apple_transaction_id` exist; `subscriptions.apple_*` and `apple_notification_log` appear only in generated types. No StoreKit or App Store notification code. Web billing actions assume Stripe and may misreport or overwrite Apple-origin subscription state (inferred; 4.7).
12. **Universal links:** the AASA file covers `/invite/*`, `/auth/reset-password*`, `/auth/confirm*`. The web has no `/auth/confirm` page, and `/r/*` is not associated (1.12, 9.1).
13. **Legal documents are generated PDFs** (`/privacy.pdf` dated 2026-11-23, `/terms.pdf` dated 2026-07-12) and already describe the iOS app, App Store billing, and Apple-handled refunds. No other page, help article, or email mentions an app (1.12).
14. **Schema drift in both directions** between `shared/types/database.types.ts` and `supabase/migrations` (3.0), so the migrations folder alone does not describe the live database.
15. **Worth verifying against the live database:** the only `users` UPDATE policy in the repo is `auth.uid() = id` with no column restriction, and no migration here adds a guard for `legacy_free`, `is_owner`, or `subscription_tier` (3.5). The snapshot cannot show whether production has an out-of-band guard.

How this document was produced: sections 1 to 6 were each compiled by a separate reader over the relevant files and then spot-checked against source (named-column greps, `exportPrint` flags, the view-mode cookie, AI model ids, the PostHog trigger, the AI rate-limiter call sites, live-cursor rendering). Items marked "(inferred)" follow from reading two code paths together and were not exercised at runtime.

---

## 1. Routes, pages, layouts, and access control

Scope: every file under `app/pages` (23 files), `app/app.vue`, `app/error.vue`, `app/layouts/*`, header/footer, auth, onboarding, dashboard, guest QR page, invites, account pages, help, legal, SEO/static. All paths are relative to the web snapshot root. Stack: Nuxt `^4.5.2`, `@nuxtjs/supabase ^2.0.10`, `stripe ^20`, `posthog-js` (`package.json:24-55`).

### 1.1 How access control actually works

There is exactly one route guard in effect: `app/middleware/auth.global.ts`. No page declares `middleware:` in `definePageMeta` (grep of `app/` for `middleware:` returns nothing outside `app/middleware`), so **`require-active.ts` and `require-plan.ts` are dead code** (they would redirect to `/subscription?payment_issue=true` and `/subscription?upgrade=<plan>`; `require-active.ts:40`, `require-plan.ts:41`). `nuxt.config.ts` `routeRules` contain no auth rules, only headers/CORS/proxy (`nuxt.config.ts:131-188`).

`auth.global.ts` logic, in order:

1. Bypass for static-shaped paths (regex on `.txt|.xml|.json|.pdf|.png|...`, line 14) and prefixes `/.well-known/`, `/api/public/`, `/_nuxt/`, `/_payload/` (line 15).
2. Unmatched routes throw a real 404 instead of bouncing to login (line 38).
3. Signed-in user, **email not verified** (checked against `public.users.email_verified_at`, cached 5 min in `app/composables/useEmailVerification.ts:7`): only `/auth/pending-verification`, `/auth/verified`, `/goodbye`, `/oauth/consent` are reachable (line 59); everything else, including `/r/*`, `/invite/*`, `/help`, `/subscription`, redirects to `/auth/pending-verification?email=...` (line 62).
4. Signed-in and verified: redirected away from `/login`, `/signup`, `/`, `/auth/forgot-password` to `/events` (line 77); everything else allowed. The comment at lines 67-72 states the hard subscription gate was removed in the "July 2026 onboarding revamp"; monetization is enforced server-side at value moments.
5. Guest (signed out): exact-match public list `/login`, `/signup`, `/`, `/features`, `/seating-chart-maker`, `/wedding-seating-chart-maker`, `/auth/pending-verification`, `/auth/forgot-password`, `/auth/reset-password`, `/auth/verified`, `/goodbye`, `/subscription`, `/help`, `/privacy.pdf`, `/terms.pdf` (lines 91-107), plus prefixes `/r/` and `/invite/` (line 113). Anything else goes to `/login?redirect=<fullPath>` (line 118).

Verification is the web app's own flag, not Supabase's `email_confirmed_at` (comment at `auth.global.ts:49`).

### 1.2 Route table

| Route (file) | Layout | Guest | Signed-in unverified | Signed-in verified | Notes |
|---|---|---|---|---|---|
| `/` (`index.vue`) | `landing` | yes | to pending | redirected to `/events` | Marketing home |
| `/features` | `landing` | yes | to pending | yes | |
| `/seating-chart-maker` | `landing` | yes | to pending | yes | Sample app, no login |
| `/wedding-seating-chart-maker` | `landing` | yes | to pending | yes | |
| `/help` | default (no `definePageMeta`) | yes | to pending | yes | |
| `/subscription` | default (no `definePageMeta`) | yes | to pending | yes | Pricing + plan management |
| `/login`, `/signup` | `auth` | yes | to pending | to `/events` | noindex |
| `/auth/forgot-password` | `auth` | yes | to pending | to `/events` | |
| `/auth/reset-password` | `auth` | yes | to pending | yes | |
| `/auth/pending-verification` | `auth` | yes | yes | to `/events` | |
| `/auth/verified` | `auth` | yes | yes | yes | |
| `/oauth/consent` | `auth` | to `/login?redirect=` | yes | yes | Supabase OAuth server consent for ChatGPT/MCP |
| `/events` (`events/index.vue`) | `landing` (renders `MainHeader` itself) | to login | to pending | yes | Dashboard |
| `/events/new` | default | to login | to pending | yes, then in-page pass gate | Redirects to `/subscription` if gate says no |
| `/events/sample` | `editor` | to login | to pending | yes | Browser-storage sample |
| `/events/:id/manage` | `editor` | to login | to pending | yes (API enforces ownership/share) | Editor |
| `/invite/:token` | `empty` | yes | to pending | yes | Collaborator invite |
| `/r/:token` | `empty` | yes | to pending | yes | Guest "Find Your Table" |
| `/account/manage` | default | to login | to pending | yes | |
| `/account/collaborators` | `empty` (renders `MainHeader` itself) | to login | to pending | yes | |
| `/account/billing` | default | to login | to pending | yes | |
| `/goodbye` | `auth` | yes | yes | yes | Post-deletion |
| `/privacy.pdf`, `/terms.pdf` | server routes | yes | yes | yes | PDFs |

No route is plan-gated at the router level. Plan/pass gating happens inside `/events/new` and in server APIs.

`app/app.vue`: wraps `NuxtLayout`/`NuxtPage` and mounts `CookieConsentBanner` globally (lines 3-6); sets canonical link, title template `"%s | A Seat Awaits"`, viewport `maximum-scale=1` (line 87), Organization + WebSite JSON-LD with `support@aseatawaits.com` (lines 49-78), and `noindex, follow` for `/account`, `/events`, `/invite`, `/r/`, `/auth/`, `/login`, `/signup`, `/goodbye` (lines 26-40). `app/error.vue`: giant status code, message, "Go Home" button calling `clearError({ redirect: '/' })`.

### 1.3 Layouts, header, footer

| Layout | Contents |
|---|---|
| `default.vue`, `auth.vue` | Identical: `MainHeader`, `AppToast`, `AppAlertDialog`, `<main class="container mx-auto px-4 py-8">` |
| `editor.vue` | Full-height `h-screen` flex column, `MainHeader`, no padding, for the event workspace |
| `landing.vue` | Toast + dialog only, full-width, no header (pages draw their own) |
| `empty.vue` | Toast + dialog + slot only |

`app/components/layout/Sidebar.vue` is an unimplemented placeholder ("TODO").

**`MainHeader.vue`** (app header): logo links to `/events` when signed in, `/` otherwise; text "A Seat Awaits" (or "ASA" on small screens) (lines 6-22). When inside an event: a "Switch Event" dropdown listing all events (direct Supabase `events` select, line 273), "Create New Event", "View All Events" (lines 25-86), and a "Quick actions" toggle (lines 88-103). Right side: `ThemeToggle` (sun/moon button flipping `colorMode.preference` between light and dark; system is the initial default, `nuxt.config.ts:95-100`, storage key `ysa_color_mode`), then either "Log in" / "Sign up" or an initials avatar menu with: name + email, **Events**, **Account Settings** (`/account/manage`), **Collaborators**, **Subscription** (`/subscription`), **Billing & Invoices** (`/account/billing`), **Help Center**, **Log out** (lines 125-193). Logout calls `posthog.reset(true)`, `auth.signOut()`, then `/login`.

**Marketing header** (inlined per landing page, e.g. `index.vue:135-166`): logo, "Features", "Pricing" (`/subscription`), "Log in", "Get Started" (`/signup`), with a mobile menu. No theme toggle on marketing pages (ThemeToggle is only imported by `MainHeader.vue`).

**`MainFooter.vue`** (used by landing pages, help, subscription): "© {year} All rights reserved.", links **Seating Chart Maker**, **Wedding Seating Chart**, **Pricing**, **Support** (`/help`), **Privacy** (`/privacy.pdf`, new tab), and a **Cookie Preferences** button that reopens the consent banner (lines 41-63). There is **no Terms link in the footer**; Terms is linked only from login/signup.

**Cookie banner** (`app/components/ui/CookieConsentBanner.vue:29`): "With your permission, we use cookies for product analytics, session replay, and ad performance measurement. We never use your data to show you ads elsewhere..." with **Deny** / **Accept**. Choice stored in localStorage `asa_consent` and mirrored to `users.analytics_consent`; GPC/DNT auto-denies without showing the banner (`app/composables/useConsentMode.ts:4,101-134`).

### 1.4 Authentication

**Methods.** Email + password only. `useAuth.login` calls `client.auth.signInWithPassword` (`app/composables/useAuth.ts:17`); `signup` calls `client.auth.signUp` (line 51). There is **no Google, Apple, or other social sign-in, and no user-facing magic-link login**: a grep of `app/`, `server/`, `shared/` for `signInWithOAuth`, `signInWithOtp`, `signInWithIdToken`, "Continue with Google", "Sign in with Apple" returns nothing (checked `useAuth.ts`, `login.vue`, `signup.vue`, `auth-hash.client.ts`). "Magic link" exists only as the internal mechanism for the verification email.

**Signup** (`signup.vue`, headline "Create an Account"): fields Full Name, Email, Password (with Show/Hide), live rule checklist, "Sign Up" button, "By signing up you agree to our Terms and Privacy Policy" (links to `/terms.pdf`, `/privacy.pdf`). Password rules (`app/utils/passwordRules.ts:20-32`): 8+ characters, an uppercase letter, a lowercase letter, a number, max 128. No symbol required at signup. Supabase leaked-password ("pwned") and weak-password errors are mapped to friendly copy (`app/utils/passwordAuthError.ts`). Blocked email domains (`shared/security/blockedEmailDomains.ts:10-35`): 21 OAST/disposable domains (oastify.com, burpcollaborator.net, interact.sh, mailinator.com, guerrillamail.com, yopmail.com, 10minutemail.com, etc., subdomains included), generic message "This email address cannot be used to sign up." Enforced client-side in `useAuth.signup` and server-side in `send-verification` (`server/api/auth/send-verification.post.ts:12-15`).

**Login** (`login.vue`, "Welcome Back"): Email, Password with eye toggle, "Forgot password?", "Log In", "By logging in you agree to our Terms and Privacy Policy", "Don't have an account? Sign up" (query string, including `redirect`, is preserved). `email_not_confirmed` errors route to pending-verification (lines 124-133). After login: `sanitizeRedirectPath(redirect)` (same-site paths only, `app/utils/sanitizeRedirectPath.ts`) or `/events`.

**Email verification flow.**
1. `signUp()` creates the Supabase user; attribution (gclid/UTMs) is saved; then the client POSTs `/api/auth/send-verification` (`useAuth.ts:128`).
2. That endpoint generates a Supabase admin **`magiclink`** link redirecting to `/auth/verified[?redirect=]` (`server/services/auth/generateVerificationLink.ts:21-27`) and emails it via Resend with subject "Confirm your A Seat Awaits account".
3. The user stays signed in but gated on `/auth/pending-verification` ("Check your email", "Your account has been created. Open the link we emailed you to verify your address and start planning."; resend link with 60 s cooldown; realtime subscription on `public.users` flips the page as soon as `email_verified_at` is set, even from another device; lines 44-47, 176-193, 229).
4. Clicking the link lands on `/auth/verified` with hash tokens; the page calls `setSession`, then POST `/api/auth/sync-verification`, which requires Supabase `email_confirmed_at`, sets `users.email_verified_at`, triggers the onboarding email, and fires a one-time server-side sign_up conversion (`server/api/auth/sync-verification.post.ts:49-80`). A PKCE variant exists at GET `/api/auth/verify?code=` which redirects to `/auth/verified?status=success|failed` (`server/api/auth/verify.get.ts:173-235`). `app/plugins/auth-hash.client.ts` handles the same hash tokens when they land on any other URL.
5. `/auth/verified` success copy: "Email Verified!" / "...We've set up a sample event so you can explore the floor plan planner right away." with a "Continue" button. Failure: "Verification Failed", friendly message, "Send a new link" (if the browser still has the session), "Back to Login" (`app/utils/verificationError.ts`).

**Password reset.** `/auth/forgot-password` ("Forgot your password?") POSTs `/api/auth/request-password-reset`, which always answers `{ sent: true }` (no account enumeration), generates a Supabase `recovery` link to `/auth/reset-password`, and emails "Reset your A Seat Awaits password" (`server/api/auth/request-password-reset.post.ts:45-78`). `/auth/reset-password` accepts hash tokens or `?code=`, shows New Password + Confirm Password, then calls `supabase.auth.updateUser({ password })` directly and redirects to `/events` after 1.5 s (lines 197-291). `server/api/auth/reset-password.post.ts` exists but nothing in `app/` calls it.

**Password rule inconsistency.** The reset page and the Change Password modal both say "Must be at least 8 characters and include: uppercase, lowercase, number, and special character" (`auth/reset-password.vue:88`, `account/manage.vue:770`) but only check length >= 8 client-side; the server `passwordSchema` does require a special character (`server/utils/validation.ts:17-23`) but is only wired to the unused reset endpoint; signup requires no symbol.

**Session handling.** Cookie-based SSR sessions from `@nuxtjs/supabase` with `redirect: false` (`nuxt.config.ts:117-125`); no custom cookie options. Server handlers use `serverSupabaseUser(event)` (cookies). A few endpoints additionally accept `Authorization: Bearer` (e.g. `server/api/onboarding/check.post.ts:9-34`). `GET /api/auth/session` returns `{ user: { id, email, full_name, subscription_tier, subscription_status, legacy_free }, plan }` or `null` when signed out (`server/api/auth/session.get.ts:7-17`); it is consumed by `useSubscriptionGate.ts:37`.

**Rate limiting.**

| Scope | Limit | Source |
|---|---|---|
| All `/api/*` (default) | 120 requests / 60 s per IP, in-memory, `Retry-After: 60` | `server/middleware/rate-limit.ts:17-18` |
| `/api/auth/send-verification` | 1 per 60 s per email; 5 per hour per IP | `send-verification.post.ts:20-23` |
| `/api/auth/request-password-reset` | 1 per 60 s per email (silently succeeds); 5 per hour per IP (429) | `request-password-reset.post.ts:7-10` |
| Login/signup themselves | Supabase's own limits only | calls go straight to Supabase from the browser |

`server/utils/authRateLimit.ts` (Upstash, then Supabase RPC `consume_auth_rate_limit`, then memory) is defined but **not imported anywhere**.

**`/oauth/consent`.** Consent screen for Supabase's OAuth 2.1 server, used when ChatGPT (MCP) connects to an account. Reads `?authorization_id`, sends guests to `/login?redirect=...`, calls `supabase.auth.oauth.getAuthorizationDetails`, shows "Authorize access", "{client} is requesting access to your A Seat Awaits account", lists "What this app can access", "ChatGPT handles", "Use the website for", "Account permissions", then **Deny** / **Allow** (`approveAuthorization` / `denyAuthorization`), then POST `/api/mcp/sync-access` and redirects to the client's `redirect_url` (`oauth/consent.vue:135-205`).

### 1.5 Onboarding after signup

- Landing spot: signup pushes to `/auth/pending-verification`; after verification "Continue" goes to **`/events/sample`** (or the invite `redirect`), `auth/verified.vue:254-259`. Login lands on `/events`.
- `app/plugins/onboarding.client.ts`: on every `SIGNED_IN` / `INITIAL_SESSION` auth event, POSTs `/api/onboarding/check` with a Bearer token; the server sends the tiered onboarding email once, only if the email is verified. It no longer provisions sample events ("Sample events are no longer provisioned in the database", `server/api/onboarding/check.post.ts:60-62`).
- **`/events/sample`**: the full editor (`EventWorkspace`) in demo mode against a localStorage mock (`app/utils/demoDb.ts`), sharing storage with `/seating-chart-maker`, so work done anonymously appears here after signup. Banner (`SampleEventBanner.vue`): "Sample event", "Rearrange this example wedding, or clear it and lay out your own. When you create your own event, this chart is copied in.", buttons **Take the tour**, **Start blank**, **Create your own event**. A timed reminder dialog titled "Keep what you built" nudges to create a real event (`events/sample.vue:54-61`).
- **`/events/new`**: awaits the create gate (GET `/api/billing/can-create-event`); not allowed redirects to `/subscription`; a failed check shows "We could not check your account" with retry (`events/new.vue:10-16, 94-97`). If the sample was customized, a pre-ticked checkbox "Start from the chart you built in the sample app" appears; on create it POSTs `/api/events/:id/import-sample` and resets the sample (lines 20-36, 150-182). `EventForm` fields: Event Name*, Description, Date, Location, Slug, optional "Start from Template" (saved templates), and a pass banner ("Your {pass} is ready... attaches to this event automatically", or a picker when several unused passes exist).

### 1.6 Dashboard (`/events`)

`events/index.vue`: "My Events" / "Manage your upcoming events and seating plans." Search box, sort select (Newest First, Oldest First, Event Date (Newest), Event Date (Oldest), Name (A-Z), Name (Z-A); persisted in localStorage `events-sort-preference`), **Create Event** button, animated particle background.

- Data: GET `/api/events`, GET `/api/invite/pending`, GET `/api/billing/passes` (lazy, client-only) (lines 311-348).
- **Event card**: name (link to `/events/:id/manage`), optional "Sample" badge, date ("No date set" fallback, UTC), description, status footer `Draft` (no date) / `Scheduled` / `Past` (`app/utils/eventPassWarning.ts:38-47`) or "Sample: explore freely". No guest/table counts on the card.
- **Card actions** ("..." menu): **Edit Details** (`EventEditModal`, the same form in edit mode) and **Delete Event** (owner only). There is **no duplicate action and no share action on the card**; sharing lives inside the editor.
- **Delete**: modal "Delete event", "All guests, tables, shapes, and sharing links for this event will be permanently removed", must type the event name, "Delete Forever"; if the event holds a paid pass an extra warning says the pass is removed with it and cannot be moved (`EventDeleteModal.vue:9-27`, `eventPassWarning.ts:28-31`). Calls DELETE `/api/events/:id`.
- **Virtual sample card**: users with no DB sample see a synthetic "Sample" card first, linking to `/events/sample`, with no menu (lines 393-416).
- **Empty state**: "No events yet" / "You haven't created any events yet. Layout your venue, invite guests, and manage seating all in one place." / "Get Started". Only shown when there is no virtual sample, so in practice new users always see the sample card. Search empty state: "No matching events" / "Clear Search".
- **Create gating**: `useCanCreateEvent.goCreateEvent()` prefetches and caches (60 s) `/api/billing/can-create-event`; allowed goes to `/events/new`, not allowed goes to `/subscription?from=create-event`, a failed check shows a toast "We could not check your account just now..." (`app/composables/useCanCreateEvent.ts:22,87-102`, `app/utils/createEventGate.ts:15-29`). Server rule (`server/utils/eventCreationGate.ts:43-108`): allowed if the user has an unattached, unrefunded Event Pass, or an active/trialing paid subscription, or `legacy_free`.
- **Pending invitations**: a "Pending Invitations" section with count badge; each card shows event name, date, "Invited by {name} as {role}", "Click to review & accept". Opens `InvitationAcceptModal` ("Accept & Open Event" / "Maybe Later") which POSTs `/api/invite/accept` (lines 80-128).

### 1.7 Guest-facing QR page (`/r/:token`)

Public, `empty` layout, noindex, CORS `*` (`nuxt.config.ts:152-158`). Token is 24 hex chars (`events.qr_code_token`, default `encode(gen_random_bytes(12),'hex')`).

What a guest sees (`r/[token].vue`):
1. Event name, heading **"Find Your Table"**, "Enter your name to see your table and where it is in the room." (lines 50-54).
2. A "Guest Name" input with live results after 2+ characters (250 ms debounce, up to 10 matches, each showing name and group), "Searching…", `No guests found matching "..."`, and a **Find My Table** button. Hints: "More than one guest matches. Tap your name in the list above." / "Type at least 2 letters of your name." (lines 402-404).
3. Result: "Welcome, {first name}!" (honorific-aware greeting, `app/utils/guestLookup.ts:63`), "Table Assignment" card with **table name** and optional table description, or "Your table is not set yet / Please ask the host or a coordinator where to sit."
4. A **room map** (`GuestTableMap`) with the guest's table highlighted plus a text location hint, shown only when the plan has more than one table (line 344).
5. Optional **"You are sitting with"** list of tablemates' names.
6. "Search Again", footer "Powered by A Seat Awaits". Error states: "We could not reach the seating chart" (Retry) and "Event Not Found".

There is **no seat number**, no dietary info, no RSVP, no check-in action; guests cannot change anything.

Data paths: SSR `GET /api/public/events/:token` (JSON-LD `SocialEvent`: id + name only, cached `max-age=60, s-maxage=300`); search runs in the browser via Supabase anon RPC `search_guests_by_qr_token(p_token, p_query, p_limit)`; `GET /api/public/events/:token/map?guest=<uuid>` returns `{ map, tablemates }` (`no-store`); `POST /api/public/events/:token/lookup` logs activity. `GET /api/public/events/:token/guests?q=` is a JSON-LD mirror of the search for agents (limit default 8, max 25).

Settings that control it: only **`events.show_tablemates`** (default false), toggled by the owner with the "Show guests who they are sitting with" switch in the share modal (`app/components/qr/ShareEventModal.vue:211-230`, saved in `EventWorkspace.vue:1652-1669`); a DB trigger rejects changes by non-owners (`supabase/migrations/20261125120000_show_tablemates_owner_only.sql`). No UI to disable or rotate the QR link was found in `app/components/qr/*`.

Privacy and abuse protections: query min 2 chars, max 100 chars, results capped at 20 by the RPC, accent/apostrophe-insensitive matching, initials alone never match (`supabase/migrations/20261126100000_guest_search_normalized_matching.sql:105-152`); only id, name, group, table name, table description are returned; the map endpoint needs both token and a guest UUID belonging to the event and returns geometry only; tablemates capped at 40 names (`shared/scanActivity.ts:83`). Rate limiting is only the generic 120/min per IP on `/api/*`; the Supabase RPC search is not rate limited by this app.

Scan activity logging (`supabase/migrations/20261123120000_guest_lookup_activity.sql`): table `guest_lookup_activity` stores one row per guest who found a seat (count + first/last timestamps) and one row per distinct missed name (3 to 80 chars, must contain a letter, max 200 missed names per event); "No IP address, device or cookie is stored". Written only by `record_guest_lookup()` via service role; hosts and collaborators read it through GET `/api/events/:id/scan-activity`.

### 1.8 Collaborator invite (`/invite/:token`)

`invite/[token].vue`: GET `/api/invite/:token` (service role; 404 "Invitation not found", 410 "Invitation has been revoked") returns `eventId, eventName, inviteeName, inviterName, status`. UI: "Event Invitation", "Hi {name}," / "Welcome!", "{inviter} has invited you to collaborate on the event “{event}”". Signed out: "To accept this invite and join the event, please sign up or log in." with "Continue to sign up / log in" (`/login?redirect=/invite/:token`; the redirect survives signup and verification). Signed in: shows the account email and **Accept & Open Event**, POST `/api/invite/accept` (RPC `accept_event_invitation`), then `/events/:id/manage`. Errors: wrong email (403, shows "Sign in with a different account" which signs out and returns), already used (409), owner's plan no longer supports collaboration, collaborator limit reached (`server/api/invite/accept.post.ts:33-63`). This path is in the Apple universal-links file (see 1.12).

### 1.9 Account pages

**`/account/manage`** ("Manage Account"):
- *Profile Information*: Full Name and Email Address, **read-only**. There is **no edit-name and no change-email UI**.
- *Subscription*: "Current Plan: {label}" with badge (Active / Trial / Canceling / Payment Issue), renew/access-until date, "Upgrade Plan" or "Manage Subscription" (both go to `/subscription`), "Resume Plan", past-due alert with "Update Payment Method" (Stripe portal), plan feature summary, link to Billing & Invoices.
- *Security*: "Change Password" modal (current, new, confirm; re-authenticates with `signInWithPassword`, then `updateUser`).
- *Privacy Rights & Data* (comment says TDPSA compliance): GPC "Privacy Signal Detected" notice, Cookie Preferences (On / Off / Not set, "Change Choice"), **Download My Data** (GET `/api/account/export-data`, JSON file covering profile, events, shares, invitations, guests, tables, shapes, subscription, onboarding status, import prefs), "Your Privacy Rights" list, link to `/privacy.pdf`.
- *Delete Account*: type full name (or email if no name) to confirm, "Delete Forever". POST `/api/account/delete` cancels every Stripe subscription and requires Stripe to confirm none remain (else 502 and no deletion), signs out all sessions, then `auth.admin.deleteUser` cascades all data (`server/api/account/delete.post.ts:95-160`). Client signs out and goes to `/goodbye` ("Account Deleted", "Your account and all associated data have been permanently removed.", "Return to Login"). The endpoint has **no handling for Apple subscriptions**.

**`/account/collaborators`** ("Collaborators" / "Manage who has access to your events"): GET `/api/account/collaborators`. Shows a limits card (per-event max, "Collaboration is enabled by your Event Pass" / "...on your plan" / "Your current plan doesn't include collaboration. Get a Premium Pass or go Pro"), stats (Active Collaborators, Pending Invites, Unique People), "Collaborators by Event" accordion with `current/max`, per-collaborator role select (Viewer / Editor via PATCH `/api/events/:id/sharing`), remove-from-event (DELETE `/api/account/collaborators/remove-from-event`), and an "All Collaborators" list with remove-from-all (DELETE `.../remove-from-all`). Inviting is not done here ("opening an event and using the Share feature").

**`/account/billing`** ("Billing"): "Your Event Passes" list (GET `/api/billing/passes`; "Each pass is a one-time purchase that covers one event and never expires."), "Current Subscription" card ("No subscription" + "You do not need one..." for pass-only buyers; Resume / Manage Billing (Stripe portal) / Upgrade), "Payment Failed" alert, next billing date and amount, "Invoices" list from GET `/api/billing/invoices` with hosted invoice links; pass buyers are told passes create no invoices and to email support for a receipt (lines 374-378).

**`/subscription`** ("Plans & pricing", subhead "Planning one event? Buy a pass. Planning events for a living? Go Pro."). Public. One row of three pass cards plus a Pro card, labels "Event Passes · pay once, per event" (line 1271). Visible pricing copy (from `shared/billing/plans.ts:430-512, 176-202`, cards in `app/components/subscription/PassCard.vue`, `ProCard.vue`):

| Tier | Price copy | Tagline | Feature bullets |
|---|---|---|---|
| Starter Pass | "$9.99", "one-time · per event", "Up to 50 guests" | "Everything you need for an intimate event" | One event, up to 50 guests; Guest QR code (guests scan to find their table); Floor plan editor; Drag & drop seating; Export & print floor plans |
| Standard Pass ("Most Popular") | "$19.99" one-time, "Up to 150 guests" | "The right size for most weddings" | Starter list plus "AI guest & floor plan import" |
| Premium Pass | "$39.99" one-time, "Up to 500 guests" | "Big guest lists, planned together" | Standard list plus "Real-time collaboration (2 collaborators)" |
| Pro ("For planners") | "$49/month" or "$490/year" ("/mo, billed annually", "2 months free"), "Cancel anytime" | "One subscription for professional planners and venues" | 100 events; Guest QR code for every event; Up to 1000 guests per event; AI guest & floor plan import; Real-time collaboration; Up to 5 collaborators per event; Priority support |

Footnote: "Passes never expire, so you can plan, export, and revisit your event anytime. Pro is billed monthly or yearly and can be canceled whenever you like." Other states: Stripe return banners ("Confirming your payment…"), "Your passes are still active" explainer when arriving from Create Event, sample carry-over recap, legacy Free notice ("1 event and up to 25 guests"), legacy plan notice (Core / Essentials / Signature still renew but are no longer sold), current plan summary with Resume / Manage Billing / Cancel Plan, "Your passes" list, a pass purchase modal that picks which event the pass applies to (upgrades charge only the difference), and cancel / downgrade / upgrade-proration modals. Signed-out buyers are sent to `/signup?redirect=...` and checkout auto-launches after verification (lines 382, 676-700, 794-796). Live Pro prices come from GET `/api/billing/prices`. No mention of Apple/App Store purchases on this page.

### 1.10 Help Center (`/help`)

Hero "How can we help?", instant search over sections and FAQs, a 15-second overview video, sticky "On this page" nav, "Need a hand? We usually reply within a day." with `mailto:support@aseatawaits.com`. No contact form or chat. Emits FAQPage + HowTo JSON-LD.

Sections and sub-headings (`help.vue:222-229, 541-981`):
1. **Getting Started**: 1. Create Your Account, 2. Create an Event, 3. Set Up Your Tables, 4. Add Your Guests, 5. Assign Seating, 6. Share with Guests
2. **Floor Plan & Tables**: Navigation, Table Types (Rectangle 4'/6'/8', Square 48", Round 48"/60"/72", Custom; "24 pixels = 1 foot"), Rooms & Boundaries, Grid & Snap, Decorative Shapes, AI Floor Plan Import (PNG/JPEG/WebP/PDF up to 25 MB), 3D Preview, Templates, Table Details Panel, View Modes, Keyboard Shortcuts (0, 1, 2)
3. **Guest Management**: Adding Guests, Guest Information, Search & Filter, Drag & Drop Seating
4. **AI Guest Import**: Supported File Types, How It Works, Tips for Best Results
5. **Sharing & QR Codes**: Share Your Seating Chart, What Guests See
6. **Real-Time Collaboration**: Invite Collaborators, Live Collaboration Features, Managing Access
7. **Plans & Pricing**: comparison table (Price, Events, Guests per Event, Collaborators, AI Guest Import, Real-Time Collaboration, Export & Print)
8. **FAQ** (12 questions, lines 43-100): How do I create my first event? / What's the best way to add a lot of guests? / Can I import my venue's floor plan? / How do I assign guests to tables? / How can I share my seating chart with guests? / Can multiple people work on the same event? / What table types are available? / **Can I use this on my phone?** / What are the limits on my pass or plan? / How do I remove a guest from a table? / How do I zoom in and out on the floor plan? / What is the 3D Preview?

The mobile answer is "Yes! A Seat Awaits is fully responsive..." (line 80). **The help center never mentions an iOS app.**

### 1.11 Marketing pages

No testimonials, star ratings, customer counts, or logos appear on any marketing page (grep for testimonial / aggregateRating / "trusted by" is empty). Numeric claims are prices, guest caps, and "25 to 1,000 guests".

| Page | Headline and key copy | Sections | CTAs and where they go |
|---|---|---|---|
| `/` | Eyebrow "Where every guest matters"; H1 "A Seat Awaits"; "Seating charts and QR lookup without the chaos."; chips "No account needed to try it", "Pay once per event, from $9.99", "Passes never expire" | Hero (desktop drone video); "Don't just look at it. Try it." sample showcase; "What is A Seat Awaits?"; "Master the seating plan" (Import Guests, Design Layout, Seat & Export); "Watch a seating chart come together"; feature cards (AI-Assisted Guest Import, Smart Floor Plans, Guest Management, Instant Sharing); 5 FAQs; closing "Ready to find your seat?" + "One-time Event Passes from $9.99. No subscription." | **Try the sample app** to `/seating-chart-maker` (primary); **Create an account** / **Get started** to `/signup`; "View pricing" to `/subscription`; "Watch step-by-step guides" to `/help`; signed-in sees "Go to Dashboard" |
| `/features` | "Everything you need to plan perfectly." | "Everything you need, in motion" with 5 video rows (Floor plans, AI guest import, Seating, Sharing, Real-time collaboration); "Why Choose A Seat Awaits" (Save Time, Easy Collaboration, Secure & Private, Always Accessible); "Feature questions" (5 FAQs); "Ready to transform your planning?" | **Get started** to `/signup`; "View pricing"; "Browse all guides" to `/help`. No pricing figures on this page |
| `/seating-chart-maker` | "Seating Chart Maker and Generator"; "Sample app. No account needed." | The live editor embedded with a sample wedding (localStorage; capped at 200 guests / 30 tables per its FAQ); toolbar Start blank / Reset sample / **Sign up to keep it**; "Three steps to a finished seating chart"; "How to make a seating chart" (5 steps); "Choosing your table layout"; "Not just for weddings"; FAQ; "Ready to seat your real guest list?" | Sign-up links carry `utm_source=demo&utm_medium=landing&utm_campaign=seating-chart-maker` (line 37); "See pricing" |
| `/wedding-seating-chart-maker` | "Your whole reception, on one screen."; "No account needed. Event Passes from $9.99." | 5 showcase clips; "One wedding. One price." with Starter $9.99 (Up to 50 guests), Standard $19.99 (Up to 150 guests, AI import), Premium $39.99 (Up to 500 guests, 2 collaborators); "Planners: Pro at $49/month or $490/year."; 3 FAQs; "Your reception, seated." | **Explore the sample app** to `/seating-chart-maker`; "View pricing"; header "Get Started" to `/signup` |

Home FAQ pricing answer: "You buy a one-time Event Pass per event, with no subscription. Passes start at $9.99, never expire... Pro is $49/month for 100 events with collaboration and priority support." (`index.vue:30-33`). Homepage JSON-LD declares `SoftwareApplication` with `operatingSystem: 'Web'` and offer price 9.99 (lines 66-79).

Copy inconsistency: the home sample section says "nothing you build there carries over" (`index.vue:357`) while `/seating-chart-maker`, `/events/sample`, and `/events/new` all promise and implement carry-over.

### 1.12 Legal

Privacy and Terms are **server-generated PDFs, not HTML pages**: `server/routes/privacy.pdf.ts` and `terms.pdf.ts` render with `pdfkit` from `server/utils/legal/privacyContent.ts` (22 sections) and `termsContent.ts` ("Who We Are" + 25 sections), served inline with `X-Robots-Tag: noindex, nofollow`. URLs are configurable (`NUXT_PUBLIC_PRIVACY_POLICY_URL`, `NUXT_PUBLIC_TERMS_URL`), defaulting to `/privacy.pdf` and `/terms.pdf`. There is no HTML privacy or terms route under `app/pages`.

- Entity: "Heartline Event Solutions LLC, a Texas limited liability company", registered address 5900 Balcones Drive STE 100, Austin, TX 78731, support@aseatawaits.com, governing law Texas, venue Travis County (`nuxt.config.ts:193-205`).
- Dates: Terms last updated **2026-07-12**; Privacy last updated **2026-11-23** (`legalConfig.ts:17,24`).
- Terms sections: Agreement, Definitions, Customer and Authorized Users, Eligibility, Account Security, Acceptable Use, Content, Public Links/QR Codes, Privacy Policy, AI Features (Beta/Experimental), Subscriptions/Event Passes/Billing, Service Changes, Third-Party Services, ChatGPT App (MCP), IP, Data Export/Retention/Deletion, Confidentiality, Suspension, Disclaimers, Limitation of Liability, Indemnification, Notices, Export Controls, Arbitration and Class Action Waiver, Miscellaneous.
- Privacy sections: Introduction, Scope, Information We Collect, Guest List Data You Upload, How We Use, How We Share, AI Processing, Product Analytics/Session Recording/Advertising Measurement, Data Retention and Deletion, Data Security, Your Privacy Rights, Children's Privacy, International Transfers, European Users, California, Texas (TDPSA), Use Through ChatGPT, MCP Server Data Processing, Cookies, Third-Party Links, Changes, Contact.

**Mobile / Apple is mentioned in both documents:**
- Terms §11 (`termsContent.ts:112`): "Purchases made in our iOS app (including Event Passes and Subscriptions) are billed and processed by Apple... Subscriptions purchased through the App Store are managed and canceled in your Apple account settings, and refunds for App Store purchases are handled by Apple... (you can request one at reportaproblem.apple.com). Apple is not a party to these Terms and is not responsible for the Service."
- Privacy §2 scope lists "Our iOS app and other mobile and responsive experiences" (line 28); §3 says iOS purchases "are billed and processed by Apple through the App Store; we receive transaction and entitlement information... but never your payment card details" (line 55); §6 lists "Payment processing (Stripe; Apple for iOS in-app purchases)" (line 137); §20 links Apple's privacy policy (line 540).
- Analytics (§8): PostHog "on our website and iOS app"; "App lifecycle events in the iOS app (such as app opened, backgrounded, installed, or updated)"; "We do not record session replays in the iOS app." Google Analytics 4 and Google Ads conversion measurement on the web, cookie-banner gated, hashed-email Enhanced Conversions only with consent.
- Cookies (§19): analytics/ad cookies "set only after you accept our cookie banner"; GPC and Do Not Track honored.
- AI (§7): guest import data "is transmitted to and processed by Vercel AI and its underlying AI providers"; Terms §10 calls AI features "Beta/Experimental". The privacy AI section names guest import only, not floor-plan import.
- Children (§12): "not directed to children under the age of 13"; account holders must be the age of majority; children may appear as event guests with parental consent (COPPA and TDPSA cited).
- Deletion (§9): "You may delete your account at any time through account settings or by contacting support"; promises a "30-day grace period during which you can export your data or request account restoration", backups up to 90 days, payment records 7 years. The implemented web deletion is immediate and irreversible, which does not match the stated grace period.
- Refunds (Terms §11): "Fees are non-refundable except where required by law or expressly stated at purchase."

**Apple universal links**: `public/.well-known/apple-app-site-association` lists app IDs `E57CY48622.heartlineeventsolutionsllc.A-Seat-Awaits` and `.dev`, with paths `/invite/*`, `/auth/reset-password*`, `/auth/confirm*`. No `app/pages/auth/confirm.vue` exists, so `/auth/confirm` is a 404 on the web; `/r/*` is not in the list, so QR scans always open the web page.

### 1.13 SEO and static surface

- `server/routes/sitemap.xml.get.ts:34-47`: `/`, `/seating-chart-maker`, `/wedding-seating-chart-maker`, `/features`, `/subscription`, `/help`, `/llms.txt`, `/openapi.json`. Login and signup are deliberately excluded.
- `public/robots.txt`: disallows `/api/`, `/account/`, `/events/`, `/auth/`, `/invite/`, `/r/`, `/goodbye`; allows `/privacy.pdf`, `/terms.pdf`, `/llms.txt`, `/openapi.json`, `/.well-known/ai-plugin.json`, `/api/public/`.
- `public/llms.txt` (52 lines): product summary, plans ("There is no free plan and no free trial. Creating an account costs nothing."), URLs, the two public endpoints. It names the company "Heart Line Solutions LLC, Austin TX" (line 52), which differs from the legal entity name. It does not mention the iOS app.
- `public/site.webmanifest`: name "A Seat Awaits", short_name "A Seat", `display: standalone`, theme/background `#43204f`, two maskable icons. No `start_url`, no service worker found.
- Other: `public/openapi.json` and `.well-known/ai-plugin.json` (read-only QR lookup for agents), server routes `.well-known/mcp-app.json`, `oauth-protected-resource`, `openai-apps-challenge`, `gtag-init.js`, two Google site-verification HTML files.
- `nuxt.config.ts`: head title "A Seat Awaits", description "A Seat Awaits is seating chart and guest-list software for weddings, galas, and events...", favicons, manifest link, gtag scripts. Modules: `@nuxtjs/supabase`, `@pinia/nuxt`, `@vueuse/nuxt`, `@nuxtjs/color-mode`. Nitro: 10 MB body limit, PostHog reverse proxy at `/ingest/**`. No smart-app-banner meta tag (`apple-itunes-app`) is present.
- `runtimeConfig` key names. Server: `legalEntityName`, `legalEntityType`, `legalRegisteredAddress`, `legalSupportEmail`, `legalSupportMailingAddress`, `legalGoverningLaw`, `legalVenue`, `canvaClientId`, `canvaClientSecret`, `canvaRedirectUri`, `canvaAllowedEmails`, `stripeSecretKey`, `stripeWebhookSecret`, `stripeBasicPriceId`, `stripeProPriceId`, `stripeElitePriceId`, `stripePriceCore`, `stripePriceCoreYearly`, `stripePriceEssentials`, `stripePriceSignature`, `stripePriceElite`, `stripePriceEssentialsYearly`, `stripePriceSignatureYearly`, `stripePriceEliteYearly`, `stripePricePassStarter`, `stripePricePassStandard`, `stripePricePassPremium`, `supabaseServiceKey`, `openaiApiKey`, `aiGatewayApiKey`, `posthogPersonalApiKey`, `posthogProjectId`, `mcpOperatorEmails`, `mcpReviewerEmails`, `marketingAgreementStartDate`, `resendApiKey`, `resendWebhookSecret`, `inviteFromEmail`, `ga4MeasurementId`, `ga4ApiSecret`, `googleAdsDeveloperToken`, `googleAdsCustomerId`, `googleAdsRefreshToken`, `googleAdsClientId`, `googleAdsClientSecret`. Public: `privacyPolicyUrl`, `termsUrl`, `siteUrl`, `supabase.url`, `supabase.key`, `posthogKey`, `posthogHost`, `googleAdsId`, `googleAdsCheckoutLabel`, `googleAdsPurchaseLabel`, `googleAdsSignupLabel`, `ga4MeasurementId`. There are no Apple/App Store keys in the web runtime config.

### 1.14 Gap-analysis flags from this section

1. Web auth is email/password only; no social or Apple sign-in exists to mirror.
2. Web verification uses its own `users.email_verified_at` flag set by web endpoints (`/api/auth/verify`, `/api/auth/sync-verification`); any other client must set or honor the same flag or users will be gated on the web.
3. Profile name and email cannot be edited anywhere on the web.
4. Web account deletion cancels Stripe only; it has no path for Apple-billed subscriptions, and is immediate despite the policy's 30-day grace wording.
5. The AASA file routes `/auth/confirm` to the app, but the web has no such page.
6. Legal PDFs already cover the iOS app and Apple billing; the help center, pricing page, marketing pages, `llms.txt`, and JSON-LD (`operatingSystem: 'Web'`) do not mention an app at all.
7. Guest QR page features the web has: room map with highlighted table and location hint, opt-in tablemates, fuzzy name matching, scan-activity logging.
8. Dead or unused code: `require-active.ts`, `require-plan.ts`, `server/utils/authRateLimit.ts`, `server/api/auth/reset-password.post.ts`, `layout/Sidebar.vue`.


---

## 2. The event editor

The editor is `app/pages/events/[id]/manage.vue` rendering `app/components/events/EventWorkspace.vue`. It is covered in two parts: 2A (guests, groups, import, seating assignment, views, search, stats, exports, sharing, QR settings, event settings, sample event) and 2B (tables, chairs, canvas, rooms, decor shapes, templates, AI floor-plan import, 3D view, floor-plan export).

### 2A. Event editor: guests, seating, exports, sharing, sample event

All paths are relative to the web repo root. Line numbers refer to the snapshot surveyed. "Not present" statements name the files that were checked.

Editor entry points: `app/pages/events/[id]/manage.vue` (real events and legacy DB sample events, layout `editor`), `app/pages/events/sample.vue` (signed-in browser-stored sample) and `app/pages/seating-chart-maker.vue` (anonymous sample app). All three mount the same shell, `app/components/events/EventWorkspace.vue` (3154 lines).

Placeholder components that render nothing useful and are not imported anywhere: `app/components/guests/GuestRow.vue`, `app/components/events/EventCard.vue`, `app/components/events/EventStatsBar.vue` (each is a 12-line "TODO" stub). `app/components/tables/TableList.vue` is a full component but has no importer (grep of `app/` finds none), so it is dead code. `ImportMappingStep.vue`, `ImportPreviewStep.vue`, `ImportConfirmStep.vue`, `ImportColumnSelectStep.vue`, `ImportAdvancedSection.vue` are likewise not imported by the live wizard.

---

### 2A.1 Guest management

#### Data model as the web uses it

`guests` row (`shared/types/database.types.ts:722-738`): `id`, `event_id`, `name` (single full-name string), `email`, `group_id`, `group_name`, `dietary_preference`, `notes`, `table_id`, `party_size` (default 1), `partner_id`, `tags text[]`, `created_at`, `updated_at`.

| Column | Exposed in web UI? | Notes |
|---|---|---|
| `name` | Yes, one "Name" field | No first/last split in storage. First/last are derived by splitting on whitespace for sorting (`GuestSidebar.vue:793-797`) and export (`server/utils/guestExportLogic.ts:13-17`). |
| `table_id` | Yes ("Assign to Table" select) | `Unassigned` = null. |
| `group_id` + `group_name` | Yes ("Group" select + "Manage Groups" link) | Both written together for backward compatibility (`GuestForm.vue:357-362`). |
| `dietary_preference` | Yes (2-row textarea, placeholder "Allergies, vegetarian, etc.") | Carries a consent note about health/religious data (`GuestForm.vue:129-131`). Free text, not an enum. |
| `notes` | Yes (2-row textarea, "General notes") | |
| `email` | No input anywhere | Only printed in the guest list PDF "Details" column if present (`server/utils/guestExportPdf.ts:79`), and mapped in export rows. Not in the XLSX columns. |
| `party_size`, `partner_id`, `tags` | No UI | Added by `supabase/migrations/20260619140100_guest_party_partner_tags.sql` explicitly "to back the iOS guest-detail chips". On web, `partner_id` is only read by auto-seat (`shared/autoSeat.ts`) and written by the sample seed/import-sample. `party_size` is always 1 and `tags` always `[]`. |
| `seat_index`, RSVP status, meal choice, phone, plus-one flag, children | Do not exist | No such columns in `database.types.ts`; grep for `seat_index`, `assigned_seating`, `show_seat_numbers`, `rsvp` in `app/ server/ shared/ supabase/` returns nothing for guests. `shared/types/domain.ts` has a stale `Guest` interface with `first_name/last_name/rsvp_status` that nothing uses. |

Modeling rule: one row per person, one row per seat. Couples are two rows linked by `partner_id` ("One guest = one seat, so couples are two rows linked via partner_id", `shared/demo/sampleSeed.ts:58`). There is no party row and no child concept on the web.

#### Validation limits

| Field | Limit | Source |
|---|---|---|
| name | required, 1 to 200 chars, trimmed | `server/api/guests.post.ts:12` |
| group_name | max 100 | `server/api/guests.post.ts:14` |
| notes | max 1000 | `server/api/guests.post.ts:15` |
| dietary_preference | max 500 | `server/api/guests.post.ts:16` |
| import: group_name | max 80 | `server/api/import/commit.post.ts:31`, `server/import/groupExtractor.ts:1` |
| import: dietary / notes | 500 / 1000 | `shared/import/dietary.ts:13`, `server/import/notesExtractor.ts:4` |

Edits (update) go straight to Supabase from the browser with no length validation beyond the DB (`GuestForm.vue:402-407`). Only create goes through the server so the guest cap is enforced.

#### Add / edit / delete / bulk

| Action | UI | Persistence |
|---|---|---|
| Add guest | "+ Add Guest" button in the sidebar header, modal `GuestForm` (title "Add Guest", subtitle "Capture the guest details and optionally assign a table.") | `POST /api/guests` (`GuestForm.vue:391`), then `floorPlanStore.addGuest` |
| Edit guest | Click a guest card in the sidebar (`@click="canEdit && $emit('select-guest', guest)"`), same modal titled "Edit Guest", buttons "Delete Guest" / "Cancel" / "Save Changes" | Direct `client.from('guests').update(...)` |
| Delete guest | Trash icon on the card, or "Delete Guest" inside the edit modal. Confirm dialog "Delete this guest?" / "Delete guest" (`EventWorkspace.vue:2995-3003`) | Direct delete |
| Multi-select | Per-card checkbox plus a tri-state "Select All / Deselect All" checkbox that acts on the filtered list (`GuestSidebar.vue:495-527`) | |
| Bulk assign | Header switches to "N selected" with an "Assign to Table..." select (options `Unassign` + all tables) | One `update ... in('id', ids)` (`EventWorkspace.vue:3100-3108`) |
| Bulk delete | "Delete" button in bulk mode, confirm "Are you sure you want to delete N guest(s)?" title "Delete Guests" | One `delete().in('id', ids)` |
| Bulk unassign | "Unassign" option in the bulk select | `update({table_id:null}).in(...)` |
| Inline table change | Table pill on each card opens a dropdown listing `Unassigned` and every table with `count/capacity` (`GuestSidebar.vue:364-395`) | via `assign-guests` |

There is no bulk "change group", no bulk edit of dietary/notes, no duplicate guest, no merge, and no guest reorder.

Guest cap on create (`server/api/guests.post.ts:69-133`): sample event 30 (`SAMPLE_EVENT_GUEST_CAP`, `shared/billing/plans.ts:399`); else the active Event Pass `guest_cap` (50 / 150 / 500); else the owner's subscription `guestsPerEvent` (free 25, core 50, basic 150, pro 500, elite 1000). 403 messages: "You've reached the {N}-guest cap of your {Pass}. Upgrade the pass to add more guests." / "You've reached the limit of {N} guest(s) per event on the {Plan} plan. Upgrade to add more guests." The form pre-checks the same cap and shows "Guest limit reached" with an "Upgrade Plan" link to `/subscription` (hidden for Premium Pass or `elite`) (`GuestForm.vue:26-43, 260-276`). RLS violation returns "You don't have permission to add guests to this event."

Table-full check in the form: selecting a full table blocks save with `Table "X" is full`, except when the guest is already at that table (`GuestForm.vue:336-351`).

Guest card contents (`GuestSidebar.vue:258-340`): name, editing avatars of collaborators editing that guest, group color badge (tooltip "Group: X"), amber dietary icon (tooltip "Dietary preference: ..."), notes icon (tooltip "Notes: ..."), table pill (purple when seated, orange "Unassigned").

---

### 2A.2 Groups

- Table `guest_groups`: `id, event_id, user_id, name, color, description, is_shared, created_at, updated_at` (`database.types.ts:678-690`). Name is unique per event (409 "A group with this name already exists for this event", `server/api/events/[eventId]/groups/index.post.ts:55`).
- Default groups: a DB trigger `create_default_groups_trigger` inserts six groups on every event insert: Family `#ef4444`, Family Friend `#f97316`, Friends `#eab308`, Guest `#3b82f6`, Other `#8b5cf6`, Wedding Party `#ec4899` (`supabase/migrations/20260126000002_default_guest_groups.sql:5-12`). `shared/constants.ts` `GROUP_SELECT_OPTIONS` lists the same six names.
- Color palette for the picker (`shared/constants/groupColors.ts`), 18 swatches: Purple `#43204f` (default, `DEFAULT_GROUP_COLOR`), Blue `#2563eb`, Cyan `#06b6d4`, Green `#059669`, Lime `#65a30d`, Yellow `#ca8a04`, Orange `#ea580c`, Red `#dc2626`, Pink `#db2777`, Rose `#e11d48`, Indigo `#4f46e5`, Violet `#7c3aed`, Fuchsia `#c026d3`, Teal `#0d9488`, Emerald `#10b981`, Amber `#f59e0b`, Slate `#475569`, Gray `#6b7280`. The modal also accepts a free hex value (placeholder `#000000`). Note the six default-group colors are not palette members.
- UI: `app/components/groups/GroupManagementModal.vue`, reached only from the "Manage Groups" link inside the guest form (the guest modal closes and the group modal opens, `EventWorkspace.vue:2969-2973`). Create (name, color, description, "Share across events" checkbox), inline edit of all four, delete with confirm ("N guests are assigned to this group and will be unassigned."), per-group guest count, "Shared" badge. At 8 or more groups (`MANY_GROUPS = 8`) the create form folds away and a "Find a group…" search appears.
- Sharing across events: `is_shared = true` groups owned by the user are returned for every event (`groups/index.get.ts:43`: `event_id.eq.X OR (is_shared AND user_id = me)`). Only viewing crosses events; insert/update/delete stay event-scoped (`supabase/migrations/20260126020000_shared_groups.sql`).
- Delete: FK is `ON DELETE SET NULL` on `guests.group_id`; the denormalized `group_name` is not cleared server-side (the browser sample mock clears both, `useGuestGroups.ts:117`). Rename does not rewrite `guests.group_name` in the PATCH handler; the client re-fetches guests after `updated` (`EventWorkspace.vue:2975-2988`).
- Limits: no server-side count limit on groups. The browser sample caps at 20 (`DEMO_LIMITS.guest_groups`, `app/utils/demoDb.ts:46-53`).
- API: `GET/POST /api/events/[eventId]/groups`, `PATCH/DELETE /api/events/[eventId]/groups/[groupId]`. State is shared per event via `useState('guest-groups:{eventId}')` (`app/composables/useGuestGroups.ts:11`). Groups are not in the realtime subscription.
- Imports create missing groups automatically with unused palette colors (`server/import/groupColorAssignment.ts`, `commit.post.ts:289-325`), preferring a same-named group on the event over a shared one.

---

### 2A.3 Guest import

Entry: the upload icon in the sidebar ("Import guests") and the "Import guests" quick action. `GuestImportModal.vue` picks one of two experiences by entitlement (`resolveEventEntitlement(...).aiImport`, `GuestImportModal.vue:118-123`):

| Entitlement | Experience | Header hint |
|---|---|---|
| AI import off (free, core, Starter Pass; also a sample event unless its owner's subscription includes AI import) | `ManualGuestEntry.vue` | "Type or paste guest names below" |
| AI import on (basic, pro, elite, Standard Pass, Premium Pass) | `SelfImprovingGuestImportWizard.vue` | "Supported: CSV (.csv) · Excel (.xlsx)" |

#### Path A: manual / paste (names only)

`ManualGuestEntry.vue`: one textarea ("Type or paste guest names, one per line", example John Smith / Sarah Johnson / Michael Williams), then "Review & Edit Guests" (editable rows, always one trailing empty row, "Add another guest..."), then commit to `POST /api/import/commit` with `dedupeMode: 'exact_full_name'` and only `full_name`. No group, dietary or notes. Limit warning: "That's N more names than this event's {limit}-guest limit." Sample variant: "That's more names than the sample event holds (30 total). Your own event will fit your whole list."

#### Path B: AI "self-improving" wizard (file only)

Composable `useSelfImprovingGuestImport.ts`; steps `'upload' | 'columns' | 'pick-columns' | 'review'` (line 213), progress stages `analyzing | selecting | extracting | importing | complete`.

1. Upload: drag-and-drop or "Browse files". Copy: "CSV or Excel (.xlsx) files up to 4 MB. We'll extract names and groups, then show a preview before importing." / "Your file is processed securely and never stored." Browser precheck (`shared/import/uploadChecks.ts`): `MAX_IMPORT_UPLOAD_BYTES = 4 * 1024 * 1024` (sits under Vercel's 4.5 MB body limit); picker accepts `.csv,.xlsx,.xls` but legacy `.xls` / password-protected (OLE magic bytes) is rejected with Save-As guidance; empty file rejected.
2. `POST /api/import/analyze` (multipart): parses up to `maxRowsScanned` rows, computes header signatures, samples 200 rows, ranks columns with the model and returns a `columnSelectionDecision.mode` of `auto | suggest | needs_review | force_user`.
3. Only when mode is `force_user`: "Which columns have your guest names?" picker. Otherwise columns are auto-selected (`/api/import/select-columns`, `/api/import/confirm`, which also records the learned mapping; `shareAnonymousStructure` defaults to true and has no visible toggle).
4. `POST /api/import/execute`: extracts people, then applies the guest cap to new names only (`server/import/guestCap.ts`). People already in the event pass through so a re-upload can fill in groups/dietary even when the event is full.
5. Review: editable list with two organizer tabs, "Groups" and "Dietary" (`SelfImprovingGuestImportWizard.vue:819-820`), value chips (first 12 shown, `BUCKET_PREVIEW_COUNT`), bulk "apply to visible", clear, per-row remove, add-a-guest row, duplicate badge, and a "wrong columns" panel to re-extract. Hints: "Group, Category, Side, Party, Family, and Household columns are picked up automatically." / "Meal, Dietary, Allergy and Notes columns are picked up automatically." Free-text notes are carried through silently.
6. `POST /api/import/commit`: idempotent by `importBatchId`; dedupe by exact normalized full name; duplicates keep their row but take a missing group / dietary note / notes from the file (`regrouped`, `dietaryFilled`, `notesFilled`); junk rows (emails, phones, addresses, household labels) are refused and counted as `skippedInvalid`; missing groups are created. Footer hint "Duplicates already in your event will be skipped."

Dietary normalization (`shared/import/dietary.ts:64-208`) maps synonyms to 19 canonical labels: Vegan, Vegetarian, Pescatarian, Gluten free, Dairy free, Nut allergy, Shellfish allergy, Fish allergy, Egg allergy, Soy allergy, Sesame allergy, Halal, Kosher, No pork, No red meat, Low sodium, Diabetic, Keto, Paleo. Anything else is kept as written.

AI: Vercel AI SDK `generateObject` through the Vercel AI Gateway (`createGateway`, key `AI_GATEWAY_API_KEY`) with a direct `@ai-sdk/openai` fallback (`server/import/rowExtractor.ts:42-56` and siblings). Model `IMPORT_AI_MODEL = 'gpt-5.6-luna'`, reasoning effort `low` for first pass and `medium` for repair (`server/import/importConfig.ts:24-49`). The repo rule `.cursor/rules/060-ai-import.mdc` is stale (it names `server/api/ai/import-guests.post.ts`, which does not exist).

Caps per plan (`shared/billing/plans.ts`):

| Plan / pass | AI import | attempts/hour | maxPreviewGuests | maxRowsScanned | maxChunks | Lifetime AI imports per event |
|---|---|---|---|---|---|---|
| free, core, Starter Pass | no | 0 | 0 | 0 | 0 | 0 |
| basic (Essentials), Standard Pass | yes | 10 | 500 | 2000 | 25 | Standard Pass: 20 |
| pro (Signature), Premium Pass | yes | 25 | 2000 | 2000 | 50 | Premium Pass: 50 |
| elite (Pro) | yes | 50 | 5000 | 5000 | 100 | none (hourly only) |

Important finding: the wizard endpoints (`analyze`, `execute`, `commit`) apply `maxRowsScanned` and `maxPreviewGuests` but never call `createAiImportRateLimiter` and never increment `event_passes.ai_imports_used`. The hourly limiter and the pass lifetime cap are only enforced in `server/api/events/[eventId]/import/names/preview.post.ts`, the floor-plan AI import, and the two Supabase Edge Functions (grep of `createAiImportRateLimiter` / `increment_pass_ai_imports`).

Guest-cap enforcement on import: execute returns a `cap` summary `{limit, used, remaining, kept, over, label}`; when nothing fits, 403 "Your {label} is full at N guests, so the M new guests in this file could not be added. Remove guests you no longer need or upgrade to add more." Commit re-checks and returns 403 with `data.reason = 'guest_limit'`. Collaborating editors inherit the owner's pass through a service-role read (`server/utils/importEntitlement.ts:96-152`).

#### Other import-related endpoints (no web UI caller)

- `POST /api/events/[eventId]/import/names/preview` and `.../commit`: "AI Name Import" accepting CSV, XLSX, XLS, TXT, DOCX, DOC or pasted text up to 10 MB, rate limited (429 "Too many import attempts. Try again later."). No component calls them.
- `POST /api/import/names`: older names pipeline, also uncalled.
- `supabase/functions/ai-import-guests`: the iOS twin. Accepts `{eventId, text?, fileBase64?, filename?}`, 1 MB text / 10 MB spreadsheet, 5000 rows, model `openai/gpt-5.6-luna`, extracts adults, partners and children, enforces hourly limit and the pass lifetime cap.
- There is no Canva guest import. Canva is export-only (see 2A.7).

#### Sample carry-over import

`POST /api/events/[eventId]/import-sample` (`server/api/events/[eventId]/import-sample.post.ts`), called from `app/pages/events/new.vue:154`: copies the chart built in the browser sample into a newly created event. Owner only, never into a sample event, only into an event with zero tables and zero guests (409 otherwise), applies the event's guest cap (seated guests kept first, `skippedGuests` reported), reuses the default groups by name, inserts rooms, groups, tables, shapes, guests, then partner links. Snapshot limits (`shared/demo/sampleSnapshot.ts:17-23`): rooms 4, tables 30, shapes 60, groups 20, guests 200.

---

### 2A.4 Seating assignment

Seating is table-level only. A guest has `table_id` and nothing else. There is no exact-chair assignment, no `seat_index` column, no event-level "assigned seating" switch, no "Assign seats" mode, and no `show_seat_numbers` (checked `database.types.ts` events/guests/tables rows, `EventForm.vue`, the Edit Event modal, `ShareEventModal.vue`, and a repo-wide grep). The only "seat index" is a derived, non-persisted number in the 3D preview: guests at a table are sorted by name then id and given `seatIndex` in that order (`app/composables/useFloorPlan3DAdapter.ts:121-126`).

| Gesture | Where | Behaviour |
|---|---|---|
| Drag guest card to a table on the canvas | `GuestSidebar` to `FloorplanCanvas.vue:2557-2599` | HTML5 drag with `dataTransfer 'guestId'`; hit test is the table's axis-aligned bounding box (`app/utils/guestDropTarget.ts`); hover highlight; refuses with toast `"X" is already assigned to "T"` or `Table "T" is full`; optimistic store update, revert on error; success/error drop animation. Custom DOM drag preview card (`useGuestDragPreview.ts`). |
| Drag guest to a table row in List view | `TableView.vue:644-684` | Same rules, row highlight. |
| Drag guest into the right-hand details panel | `TableDetailsPanel.vue:258-297` | Same rules. Empty state "Drag guests here or onto the table". |
| Drag a seated guest out of the details panel or a List-view chip onto another table | Same handlers | Moves the guest (table to table). |
| Guest to chair | Not present | Drop target is the whole table. |
| Swap two guests | Not present | No swap code (grep `swap` finds only a theme comment). |
| Unassign | X button per guest in details panel and List view rows, "Unassigned" in the per-guest dropdown, "Unassign" in bulk select | `table_id = null`. |

Capacity enforcement is inconsistent by design:

- Hard block (no override): drag-and-drop anywhere, and the guest form's table select.
- Soft warning with "Assign Anyway": the per-guest table dropdown ("Table "T" is at full capacity (N seats). Do you want to assign this guest anyway?") and bulk assign ("only has N seats available, but you selected M guests"), title "Table Capacity Warning" (`GuestSidebar.vue:568-664`).
- Nothing in the DB prevents over-capacity. The details panel shows an amber "N over" badge when over, "N open" otherwise (`TableDetailsPanel.vue:13-21`).

Auto-seat ("Seat the rest", `shared/autoSeat.ts`, pure function `planAutoSeating(guests, tables)`):

- Trigger: wand button at the bottom of the sidebar labelled "Seat the remaining N", shown only when someone is unseated and at least one seat is open (`GuestSidebar.vue:886-891`); also from the QR readiness card in the share dialog ("Seat the remaining N" / "Seat N in the open seats").
- Confirm dialog: title "Seat the remaining guests?", body "N guests will be placed in open seats, with groups and couples kept together. Guests you already seated stay where they are." plus "M will still need a seat, because there are not enough open seats." Button "Seat them".
- Algorithm: never moves a seated guest; (1) an unseated guest whose partner is already seated joins that table if there is room; (2) groups (by `group_id`, else lower-cased `group_name`) are processed largest first, preferring tables where group members already sit, whole party at the snuggest table that fits (best fit), else filling the roomiest tables with couples and singles so the party lands on as few tables as possible, splitting a couple only when no table has two seats; (3) ungrouped guests fill what is left, couples first. Tables are ordered by natural name sort for determinism.
- Result: one update per table; a dedicated undo strip "N guests seated for you. Undo" (only unseats guests still at the table auto-seat chose) with a dismiss X (`EventWorkspace.vue:3041-3098`). When nothing can be placed: "Every seat is taken. Add a table or raise a table's capacity to seat more guests."

Undo/redo (`app/composables/useFloorplanHistory.ts`, `maxHistory: 50`, in-memory per page load): item types `table | shape | room`, actions `move | resize | rotate | create | delete | update`. Guest moves, guest add/edit/delete, group changes and imports are not undoable ("Guest moves are not part of the undo history", `EventWorkspace.vue:2358`). Guard: undo of a table create (or redo of a delete) is skipped when the table has seated guests, with toast "Undo skipped: "T" has N guests seated. Move them first, or delete the table yourself." Undoing a table delete re-seats the guests it had (`reseatGuestsOfRestoredTable`). Deleting a table warns "Its N guests will go back to unassigned."

Keyboard (`EventWorkspace.vue:1916-1986`, floor plan view only, ignored in inputs/dialogs): Ctrl/Cmd+Z undo, Ctrl/Cmd+Shift+Z or Ctrl/Cmd+Y redo, Ctrl/Cmd+D duplicate table/shape, Ctrl/Cmd+C / V copy/paste table/shape, Delete/Backspace delete selected table/shape. There are no guest-specific shortcuts.

---

### 2A.5 Views and layout

- Two views: `'floorplan'` (default) and `'table'` (labelled "List"). Stored in a cookie `event-view-mode`, max-age 1 year, global rather than per event (`EventWorkspace.vue:880-889`). Toggle is a pill in `FloorplanToolbar.vue:44-66`.
- Three-column desktop layout: guest sidebar (left, `w-80`), canvas or list (center), details panel (right, `w-80`, `TableDetailsPanel` or `ShapeDetailsPanel`). The right panel is hidden in List view.
- Breakpoints: below `md` (768 px) the editor becomes a two-tab phone UI; `md` to `lg` shows the sidebar inline and the details panel as an overlay drawer; `lg` to `xl` (1024 to 1280 px) turns the guest sidebar into an off-canvas drawer toggled from the toolbar; `xl` and up shows all three columns. Selecting a table under 1024 px auto-opens the details drawer (`EventWorkspace.vue:1869`).
- Phone UI (`md:hidden`, `EventWorkspace.vue:4-76`): segmented "Guests" / "Tables" tabs (default Guests), a "QR" button, and a kebab menu with "View floor plan", "Export or print", "Edit event details" (editors), "Collaborators", "Delete event" (owner). "Tables" shows `MobileTablesView.vue`: an "Add Table" button and a natural-sorted list of buttons "Name / Seats: N · Assigned: M" with editing avatars; tapping selects the table and opens the details drawer. The floor plan canvas is reachable only through "View floor plan" and has a "Back to tables" bar. The shapes button is `hidden md:inline-flex` on phones (`FloorplanToolbar.vue:180`). Drag-and-drop of guests is HTML5 drag, so phone seating relies on the per-guest table dropdown and bulk assign.
- List view (`TableView.vue`): columns Table Name, Capacity, Shape (type picker with presets plus "Custom"), Assigned (`n/cap` + progress bar), Status (`Empty` / `Partial` / `Full`, line 545), Actions (edit, delete). Rows expand to show assigned guests as draggable chips with group badge and an unassign button; rows are drop zones; "Editing" badges show collaborator initials. Minimum width 800 px with horizontal scroll.
- Details panel (`TableDetailsPanel.vue`): name, open/over badge, Capacity, Shape, Size (ft, 24 px = 1 ft), Rotation, "Edit Table", delete, "Assigned Guests (N)" list with unassign buttons. Empty state "Click a table to view and edit details".
- Quick actions strip for editable, non-sample events (`EventStarterPanel.vue`): "Set up rooms", "Import venue plan", "Add a table", "Import guests", "Export & Print Floor Plan". Opens automatically while the event has no rooms, guests or tables; collapsed state is transient per visit (`useEventQuickActions.ts`).

---

### 2A.6 Search, filter, sort, stats

Guest sidebar (`GuestSidebar.vue`):

- Search box "Search guests...": substring match over name, group name, dietary preference and notes; a query that names a restriction also matches its canonical label, so "gf" or "celiac" finds "Gluten free" (lines 753-758, 799-809).
- Group filter: "All Groups" plus groups in use. Table filter: "All Tables", "Unassigned", "Assigned", then each table.
- Sort (default `last_name_asc`): Unassigned First, Assigned First, Last Name A-Z / Z-A, First Name A-Z / Z-A, Group A-Z / Z-A, Newest Added, Oldest Added.
- Footer stats: Total, Assigned, Open (Open = unassigned guests, not open seats).

List view: click-to-sort headers on name, capacity, shape, assigned, status with a three-step cycle (default name ascending, then descending, then ascending). No table search box.

Global search exists only inside the 3D preview (`app/components/floorplan3d/GlobalSearch.vue`, `useSearchIndex.ts`): scopes `all | guests | tables | objects`, 180 ms debounce. Nothing equivalent on the 2D editor.

Stats: `EventStatsBar.vue` is an empty placeholder. `GET /api/events/[eventId]/stats` returns `{eventId, eventName, totalGuests, assignedGuests, unassignedGuests, tableCount, totalCapacity}` but no web component calls it (grep). The RPC `event_seating_summary(p_event_ids uuid[])` returning `total_guests, seated_guests, unseated_guests, total_capacity, open_seats` was added for iOS dashboards (`supabase/migrations/20260619140000_event_seating_summary.sql`) and is unused by the web. Web event cards show no seating counts.

---

### 2A.7 Exports

| Export | Entry point | Endpoint / generator | Contents | Gate |
|---|---|---|---|---|
| Guest list XLSX | Sidebar download icon, "Export as Excel" (editors only; the whole header row is `v-if="canEdit"`) | `GET /api/events/[eventId]/guests/export.xlsx` (ExcelJS) | Sheet "Guests", frozen bold header: First Name, Last Name, Full Name, Table, Group, Dietary Preference, Notes, Created At. Sorted by name. Formula-injection guard. File `guests_{event}_{date}.xlsx` | `entitlement.exportPrint` (`server/utils/guestExport.ts:19-23`) |
| Guest list PDF | Same menu, "Export as PDF" | `GET .../guests/export.pdf` (PDFKit, `server/utils/guestExportPdf.ts`) | A4, title "{Event} - Guest List", "Exported on {date}", columns Name, Table, Group, Details (email, "Dietary: ...", "Note: ...") | same |
| Floor plan PDF | Printer icon in toolbar (floor plan view only), quick action, phone menu | `FloorplanExportModal.vue`, `POST /api/events/[eventId]/floorplan/export.pdf` (owned by the floor plan section) | Room selection plus an "Include guest list pages" switch ("Guest list organized by table") | `canExportPrint` |
| QR code PNG | Share dialog, "Download code as PNG" | Client-side `QRCode.toDataURL` width 520, margin 1; file `event-{slug}-qrcode.png` | Bare code | none |
| QR welcome sign PDF | Share dialog, "Print a welcome sign" | `QrSignModal.vue`, `POST /api/events/[eventId]/qr-sign.pdf` (`shared/qrSign.ts` layout, `server/utils/qrSignPdf.ts`) | See below | `exportPrint`; 403 "Printing the QR sign needs an Event Pass or the Pro plan." |
| Edit in Canva | Button in the sign modal, only when `/api/canva/status` says available | `POST /api/canva/start`, `GET /api/canva/callback` | Sends the same sign to Canva | same as sign + allowlist |
| Place cards, escort cards, CSV | Not present | grep for place/escort card finds nothing; no CSV export route | | |

CSV is import-only. There is no account-level "export all guests" in the editor (a GDPR `server/api/account/export-data.get.ts` exists outside this section).

QR welcome sign options (`shared/qrSign.ts`):

- Sizes (points): Table card 5x7 in (360x504), Letter (612x792), A4 (595.28x841.89), Tabloid 11x17 (792x1224), Poster 18x24 (1296x1728, default), Poster 24x36 (1728x2592).
- 12 templates: Classic, Romantic, Garden, Deco, Modern, Minimal, Floral, Estate, Vineyard, Velvet, Editorial, Starlight.
- 6 accent colors: Plum `#43204f`, Sage `#55695a`, Navy `#1f2f4a`, Terracotta `#a9502f`, Gold `#8a6d2f`, Charcoal `#26221f`.
- 6 embedded font roles (woff): display, serif, serifItalic, script, sans, sansBold. The font is chosen by the template, not the user.
- Text fields, each max 120 chars: Heading (defaults to event name), Call to action (default "Scan to find your seat"), Small print (default "Open your camera and point it at the code").
- Live preview and per-template thumbnails are drawn from the same layout ops as the PDF; a note says "The code prints about X in wide and scans from up to Y ft away." (10x the code width).

Canva (`shared/canvaImport.ts`, `server/utils/canva.ts`): Canva Connect API, OAuth with PKCE, single scope `design:content:write`; the server renders the sign PDF, posts it to `https://api.canva.com/rest/v1/imports` as a design-import job (title "{Event} QR sign", max 50 chars) and redirects the new tab to the returned edit URL. Nothing from Canva is stored (flow state in a 10-minute httpOnly cookie `asa_canva_flow`). Off unless `CANVA_CLIENT_ID/SECRET` are set, and optionally restricted by `CANVA_ALLOWED_EMAILS`. It does not import anything from Canva.

Gating reality check: `exportPrint` is `true` on every subscription plan including `free`, and on all three passes (`shared/billing/plans.ts`), and both client and server resolve the gate as `sub.exportPrint || pass.exportPrint`. So under the current plan table the export gate never denies; the locked states ("Available on paid plans", "See Event Passes", "Printing the sign comes with any Event Pass.") are unreachable unless the plan table changes. In the browser-stored sample, exports are blocked earlier by the demo gate.

---

### 2A.8 Sharing and collaboration

Roles: `owner` (implicit, `events.owner_id`), `editor`, `viewer` (enum `share_role`, `event_shares.role`). `useCollaborationPermissions.ts` resolves `'owner' | 'editor' | 'viewer' | 'none'` and subscribes to `event_shares` changes on channel `permissions:{eventId}:{email}` so a downgrade shows "Your permissions have been updated to view-only." and a removal shows "Your access to this event has been revoked." then redirects to `/events`.

| Capability | Owner | Editor | Viewer |
|---|---|---|---|
| View guests, tables, floor plan, 3D | yes | yes | yes |
| Add/edit/delete/assign guests, import, auto-seat, groups | yes | yes | no (controls hidden, drag disabled) |
| Guest list export (XLSX/PDF) | yes | yes | no (button hidden) |
| Tables, shapes, rooms | yes | yes | no |
| Edit event details | yes | yes | no |
| Floor plan export, QR dialog, sign | yes | yes | yes (opens) |
| "Show guests who they are sitting with" | yes | no (control hidden; DB trigger `enforce_show_tablemates_owner_only`) | no |
| Invite, change roles, remove collaborators | yes | no (403 "Only the owner can manage sharing") | no |
| Delete event | yes | no | no |

Invitation flow:

1. Owner opens "Collaborators" (mail icon). `ShareManager.vue` ("Manage Access") lists active shares with a role select and remove button, and "Pending Invitations (N)" with revoke. "Invite People" opens a form: first name, last name, email, role (default `editor`; "Viewer - Can view the event but not make changes", "Editor - Can make changes to tables, guests, and seating").
2. `POST /api/events/invite` (owner only): creates a UUID token and calls RPC `create_event_invitation_enforced`, which atomically enforces the collaborator cap, then sends the email (Resend) with link `{site}/invite/{token}`. If the email fails the invitation is revoked so no slot is consumed.
3. Invitee opens `/invite/[token]` (`GET /api/invite/[token]` returns event name, inviter name, status; 410 if revoked), signs in with the invited email, and "Accept & Open Event" calls `POST /api/invite/accept` (RPC `accept_event_invitation`), which inserts the `event_shares` row. Errors: wrong account (403), already used (409), revoked (410), owner's plan no longer supports collaboration, limit reached.
4. Signed-in users with pending invitations also get `InvitationAcceptModal` on `/events` (`GET /api/invite/pending`).

No expiry: `event_invitations` has `status` (`pending`, `accepted`, `revoked`), `token`, delivery fields (`email_status`, `email_send_attempts`, `email_last_sent_at`, `resend_email_id`) and no expiry column; no expiry check in the accept path. The web UI has no "resend invitation" button (an Edge Function `resend-event-invitation` exists for iOS).

Collaborator limits (pending invites count toward the cap, `sharing.get.ts:76-84`): free, core, basic, Starter Pass, Standard Pass = 0 (collaboration off); pro (Signature) and Premium Pass = 2; elite (Pro) = 5. UI states: "n/max collaborators for this event", "Collaborator limit reached for this event", "Upgrade to invite collaborators" (link to `/subscription`), and on a sample event "Inviting people works on your own events".

Realtime (`useEventRealtime.ts`): one Supabase Realtime channel `event:{eventId}` with `postgres_changes` on `tables`, `shapes`, `guests`, `floorplan_rooms` (filtered by `event_id`) and `events` (by id). Inserts/updates/deletes are applied to the Pinia store; echoes of own writes are ignored by a row-equality check. Reconnect with exponential backoff, on tab focus and on `online`. `guest_groups` and `event_shares` are not on this channel. It runs for every user, with or without collaborators.

Presence (`useEventPresence.ts`): Supabase Realtime presence, not Liveblocks (no Liveblocks dependency; `app/utils/liveblocksColors.ts` is only a color helper and comments still say "Liveblocks"). Channel `event:{eventId}:presence`; payload `{userId, name, color, cursor, selectedTableId, selectedShapeId, editingTableId, editingGuestId, sleeping}`; cursors are sent by broadcast at about 30 fps (33 ms throttle), `track()` throttled to 300 ms, heartbeat 25 s, 4 s disconnect grace, idle "sleeping" after 5 minutes. UI: `CollaboratorsStrip` in the toolbar (up to 3 avatars with initials, then "+N"), `EditingAvatars` on guest cards, table rows and phone table rows (max 3), and cursor/selection presence passed to the canvas (`presence-others`, `update-cursor` props; rendering belongs to the floor plan section). For the owner, live collaboration is enabled only when the entitlement includes collaboration; an "More collaborators than plan allows" nudge appears if active others exceed the cap.

Account-level collaborators page (`app/pages/account/collaborators.vue`): `GET /api/account/collaborators` aggregates shares and pending invitations across all owned events with per-event entitlements (`resolveAccountCollaboratorAccess`), `DELETE /api/account/collaborators/remove-from-event` and `.../remove-from-all`.

---

### 2A.9 Guest-facing QR lookup settings

The share dialog (`app/components/qr/ShareEventModal.vue`, toolbar "Guest QR Code" and the phone "QR" button) is the single place for the guest page.

- Public link: `{site}/r/{events.qr_code_token}`. The token is a DB default `encode(gen_random_bytes(12), 'hex')` (`supabase/migrations/20240101000000_initial_schema.sql:27`), so every event has one from creation. There is no enable/disable switch for the public page and no token regeneration anywhere in the web app (grep for regenerate/rotate finds nothing).
- Controls: QR preview, "See what guests see" (opens the public page), "Download code as PNG", copy link, "Print a welcome sign".
- The only setting is one switch, owner only: "Show guests who they are sitting with" / "After finding their table, a guest also sees the names of the others at it. Off by default." It writes `events.show_tablemates` (`EventWorkspace.vue:1656-1672`). Tablemates are capped at 40 names (`MAX_TABLEMATES`).
- There are no toggles for "show map" or "show seat numbers". The map is always returned when geometry exists (`GET /api/public/events/[token]/map?guest=`), with table, shape and room geometry only.
- Readiness check (`shared/qrReadiness.ts`): headline "Ready to share. All N guests will find their table." or "X of N guests will find their table right now." Issue kinds: `no_guests` (blocking), `unseated` (blocking), `duplicate_names` (blocking unless the duplicates have distinct groups or share a table), `duplicate_tables` (blocking, only for tables that have guests), `no_floor_plan` (advice, when all used tables sit on one spot). Up to three examples each. Includes the auto-seat shortcut.
- Scan activity (`shared/scanActivity.ts`, `GET /api/events/[eventId]/scan-activity`, polled every 15 s while the dialog is open): "X of N guests have found their seat" with a progress bar, "Last lookup N minutes ago" or "Live", and a list of searched names that match nobody (most searched first, up to 25, auto-resolved once a guest with that name exists). Stored in `guest_lookup_activity` as counts and timestamps only, no IP or device. Empty state: "No one has looked up a seat yet. This updates as guests use the code."

---

### 2A.10 Event settings

Fields (events row): `name`, `description`, `date`, `location`, hidden `slug`, plus `qr_code_token`, `show_tablemates`, `is_sample`, legacy `room_width_ft/room_height_ft`. There is no event type, no venue address fields, no timezone, no guest-count target, and no assigned-seating switch.

| Operation | UI | Details |
|---|---|---|
| Create | `/events/new`, `EventForm.vue` ("Create Event") | Event name (required, placeholder "My Wedding"), Description, Date (`type=date`), Location ("Venue Name"), optional floor plan template picker, and a pass banner ("Your {Pass} is ready ..." or a select when several unused passes exist). `POST /api/events` validates name 1-200, description max 2000, date ISO datetime, location max 500, slug 3-100 `[a-z0-9-]`, optional `pass_id` (`server/utils/validation.ts:66-96`). Gate: needs an unattached Event Pass, an active subscription, or a legacy-free account; else 403 "An Event Pass is required to create your event. Pick a pass sized to your guest list to get started." Plan event limits: free 1, core 1, basic 3, pro 10, elite 100 (sample events excluded). A DB trigger enforces the same rule. |
| Edit | Pencil in the toolbar (inline modal in `EventWorkspace.vue:498-570`) and "Edit Details" on the events dashboard (`EventEditModal` wrapping `EventForm`) | Name, Date, Location, Description. Direct Supabase update, no server validation. Available to editors. |
| Delete | Trash in the toolbar, dashboard menu "Delete Event", phone menu (owner only) | Typed confirmation of the event name (workspace: case-insensitive; dashboard `EventDeleteModal`: case-sensitive), copy-name button. Text: "Are you sure you want to delete this event? All guests, tables, shapes, and sharing links for this event will be permanently removed. This action cannot be undone." If a pass is attached: "This event has a {Pass}. Deleting the event also removes the pass, and it cannot be moved to another event afterwards." Button "Delete Forever". `DELETE /api/events/[eventId]`; FK cascades remove tables, guests, shapes, groups, shares, invitations, lookup activity and the pass row. |
| Duplicate event | Not present | No duplicate/clone in `app/pages/events/index.vue`, `EventForm.vue` or `server/api/events*`. "Duplicate" exists only for tables and shapes. |

Dashboard sort options for events: Newest First, Oldest First, Event Date (Newest/Oldest), Name A-Z/Z-A; card status `Draft | Scheduled | Past` (`app/utils/eventPassWarning.ts:38`).

---

### 2A.11 Sample event

Product wording rule (`AGENTS.md:38-40`): "Never call the sample experience a "free demo". It is "the sample app"." UI strings use "Sample event", "sample app", "Sample: explore freely". (Code identifiers and one DB error string still say "demo".)

There are three variants, and the web no longer provisions the DB one:

| Variant | Storage | Who | Route |
|---|---|---|---|
| Anonymous sample app | Browser `localStorage` key `asa-demo-floorplan-v1` | Signed-out visitors | `/seating-chart-maker` |
| Virtual sample event | The same `localStorage` store | Signed-in web users without a DB sample; shown as a synthetic "Sample" card on `/events` (`app/pages/events/index.vue:393-413`) | `/events/sample` |
| DB sample event (`events.is_sample = true`) | Supabase rows | Legacy web users, and every iOS user | `/events/{id}/manage` |

- Web provisioning was removed: `server/api/auth/verify.get.ts:29` and `sync-verification.post.ts:82` say "Sample events are no longer DB-provisioned: new users get the virtual sample at /events/sample, backed by browser storage." `server/utils/sampleEvent.ts` (ensureSampleEvent) no longer exists, though comments in `shared/demo/sampleSeed.ts` and the Edge Function still reference it.
- iOS provisioning: Edge Function `supabase/functions/provision-sample-event` creates the DB sample once per user (marker `users.sample_event_provisioned_at`, unique index `events_one_sample_per_owner`); a deleted sample stays deleted.
- Demo mode mechanics: `useDemoMode()` (`useState('asa-demo-mode')`) swaps the Supabase client for `createDemoClient()` in `app/utils/demoDb.ts`, an emulation of the query builder over arrays for `events, tables, guests, shapes, floorplan_rooms, guest_groups`. No network traffic, presence inert, realtime not needed.

Seed (`shared/demo/sampleSeed.ts`, mirrored in the Edge Function): event "Emma & James's Wedding", location "The Grand Ballroom", date 60 days out, room "Reception Hall" 46 ft x 32 ft, 6 tables (Head Table rectangle capacity 6; Table 1 to Table 5 circles capacity 8; 46 seats), 26 guests of whom 22 are seated and 4 deliberately unseated (David Chen, Nina Brooks, Sam Brooks, Cousin Alex), 8 partner pairs, 5 groups (Wedding Party `#8b5cf6`, Bride's Family `#ec4899`, Groom's Family `#3b82f6`, College Friends `#10b981`, Work Friends `#f59e0b`), dietary examples Vegetarian, Gluten-free, Vegan, Halal.

Limits:

| Limit | Browser sample | DB sample |
|---|---|---|
| Guests | Add Guest form stops at 30 because the mock event has `is_sample: true` ("The sample event is full / The sample holds 30 guests so there's room to experiment. Your own event holds your whole guest list."). The store itself allows 200. | 30, enforced by `/api/guests`, the `guests_sample_cap` trigger and the form |
| Tables / shapes / rooms / groups | 30 / 60 / 4 / 20 (`DEMO_LIMITS`); error "Sample app limit reached (N ...). Sign up to keep building your real event." | plan-independent, no special cap |
| Guest import | Blocked by gate modal | Manual entry for a free-tier owner (no pass can be attached); total still capped at 30 by the DB trigger |
| Guest list export | Redirects to `/signup?...utm_content=guest-export` whenever demo mode is on (`GuestSidebar.vue:699-701`), which includes the signed-in virtual sample | Allowed (export gate is always true) |
| Floor plan export, QR/share, collaborators | Gate modal instead of the feature | Export and QR work; inviting is disabled ("Inviting people works on your own events") |
| AI floor plan import | Hidden entirely | Modal receives `is-sample` |
| Rename / re-date / change QR token | Local only | Blocked by trigger `enforce_sample_event_rules` ("The sample event is a demo and cannot be customized"); `is_sample` is immutable |
| Event Pass purchase | n/a | 400 "The sample event is free to explore and never needs a pass. Buy a pass to create your own event." |
| Counts against event allowance | no | no (`events.post.ts:75`) |

Gate modal copy in the browser sample (`EventWorkspace.vue:1596-1625`): titles "Print your seating chart", "Share your seating chart", "Plan it together", "Import your guest list"; body "Sign up to plan your own event and {action}." (anonymous) or "This is the sample event. Create your own event to {action}." (signed in); buttons "Sign up" / "Create your own event" and "Keep exploring".

Banner (`SampleEventBanner.vue`): pill "Sample event"; text "We set up this example wedding so you can explore: move tables, seat guests, break things. Nothing here affects your real plans." (DB sample) or "Rearrange this example wedding, or clear it and lay out your own. When you create your own event, this chart is copied in." (browser sample); buttons "Take the tour", "Start blank" (browser sample only; confirm "Start with an empty room?" / "Clear the sample"), "Create your own event".

Tour (`SampleEventTour.vue`): 15 spotlight steps anchored to `data-tour` attributes; steps whose anchor is not visible (for example on a phone) are skipped. Titles in order: "Welcome! This is a sample event", "This is the floor plan", "Two ways to see your event", "Add a table", "Tables vs. shapes: what's the difference?", "Already have a floor plan?", "Your guests live here", "Import your guest list", "Export your guest list", "Edit event details", "Print or export the floor plan", "Guests find their own seat", "Add collaborators", "Your account lives up here", "Ready to plan for real?" (which quotes "a one-time Event Pass sized to your guest list (from $9.99, no subscription)"). Auto-plays once per account, tracked in `user_onboarding.tour_completed_at / tour_skipped_at`; never auto-plays without a session.

Reminder (`useSampleEventReminder.ts`): one alert after 5 minutes (retry after 30 s if another dialog is open). DB sample: "Quick heads-up: you're in the sample event. It's perfect for poking around, but it won't turn into your real event. When you're ready, start your own and build it there." Browser sample: title "Keep what you built", "...Create your own event and this chart is copied in, so you carry on where you left off." Buttons "Create my own event" / "Keep exploring" (anonymous: "Sign up and keep it").

Conversion: "Create your own event" runs the pass-first gate (`useCanCreateEvent().goCreateEvent`), landing on `/events/new` when the user can create or on `/subscription?from=create-event` when a pass is needed. On `/events/new`, if the browser sample was customized (`isSampleSnapshotCustomized`: any shape, any table or guest count change, any moved table or re-seated guest), the form offers to bring "Your N tables, M guests" along; after create it calls `import-sample`, resets the browser sample to the seed, and toasts "Your chart from the sample app came with you." (or reports guests that did not fit the pass cap). The DB sample cannot be converted or copied; it is a separate event that stays in the list.


---

### 2B. Event editor: tables and floor plan

Scope: everything the web editor does with tables, the 2D canvas, rooms, decor shapes, templates, AI floor-plan import, the 3D preview and floor-plan export. All paths are relative to the web repo root. Host component for every piece below is `app/components/events/EventWorkspace.vue` (3154 lines), which mounts `FloorplanToolbar`, `FloorplanCanvas` (lazy, line 674), `TableView`, `TableDetailsPanel`, `ShapeDetailsPanel`, `TableForm`, `ShapeForm`, `FloorplanSettings`, `FloorplanExportModal`, `FloorplanAiImportModal`, `MobileTablesView` and the lazy `FloorPlan3DViewer` (lines 141-455, 649, 1382).

Things that were asked about but do NOT exist on the web (checked files listed in each subsection): banquet / head / sweetheart / serpentine / half-round table types, seating-sides setting, per-seat assignment (`seat_index`), seat numbers, guest initials or names on chairs, table color, table lock, bulk "add N tables" UI, multi-select, marquee select, resize handles on tables, arrow-key nudge, built-in starter layouts, typed decor shapes (dance floor, bar, DJ as enum values), shape color, z-order controls, PNG export, page size / orientation choice, legend, per-table pages, plan gating on 3D, pinch zoom, a "use desktop" message.

### 2B.1 Tables

**Data model.** `tables` row (`shared/types/database.types.ts`, `tables.Row`): `id, event_id, name, shape (table_shape enum), capacity (int, DB default 8), width, height (px), position_x, position_y (px, top-left), rotation (degrees), description, is_custom, created_at, updated_at`. Enum `table_shape = "circle" | "rectangle" | "square" | "oval"` (same file, line 2219). There is no color, locked, seating-sides, room_id or z-index column.

**Scale constant.** `PIXELS_PER_FOOT = 24` (`shared/tables/tableTypes.ts:15`), so 1 inch = 2 px. Re-declared locally in `FloorplanCanvas.vue:728`, `EventWorkspace.vue:2465`, `server/utils/floorplanPdf.ts`.

**Table types** (`shared/tables/tableTypes.ts:17-101`). `TableTypeKey` has exactly eight values; `TableShape` for presets is `'rectangle' | 'square' | 'circle'` (oval exists in the DB enum and renderers but no preset or form option creates it).

| Key | Label | Shape | Size (px) | Real size | Capacity (also the max) |
|---|---|---|---|---|---|
| `rectangle-4ft` | 4' Rectangle | rectangle | 96 x 60 | 4 ft x 30 in | 4 |
| `rectangle-6ft` | 6' Rectangle | rectangle | 144 x 60 | 6 ft x 30 in | 8 |
| `rectangle-8ft` | 8' Rectangle | rectangle | 192 x 60 | 8 ft x 30 in | 10 |
| `square-48in` | 48" Square | square | 96 x 96 | 48 in | 4 |
| `round-48in` | 48" Round | circle | 96 x 96 | 48 in | 8 |
| `round-60in` | 60" Round | circle | 120 x 120 | 60 in | 10 |
| `round-72in` | 72" Round | circle | 144 x 144 | 72 in | 12 |
| `custom` | Custom | circle (default) | 120 x 120 | 5 ft | 8 default, no max |

`TABLE_TYPE_ORDER` lists the seven presets; `ALL_TABLE_TYPES` appends `custom`. `findTableTypeByDimensions(shape, width, height)` reverse-maps a row to its preset (used by the edit form and the list view); anything unmatched is treated as custom.

**TableForm** (`app/components/tables/TableForm.vue`). Opened from the toolbar "Add Table" dropdown with a preset already chosen, or with `custom`.

- Name (required, text). Pre-filled and pre-selected with `nextTableName(...)` so Enter accepts it (lines 82-88 of the script block).
- Table type picker: shown in edit mode (grid of the 7 presets plus custom, `changeTableType`), fixed in create mode except for the "switch to custom" escape hatch (`switchToCustom`) that appears when capacity reaches the preset max.
- Custom only: shape (`SHAPE_OPTIONS`: Round = `circle`, Square = `square`, Rectangle = `rectangle`), Width (ft) and Height (ft) number inputs with `min="1" max="20"` (template lines 166-189). Values are stored in px (`Math.round(ft * 24)`). Picking Rectangle resets to 8 ft x 2.5 ft; Round or Square to 5 ft x 5 ft (`selectShape`).
- Capacity: integer, `min="1"`; for presets `max` = the preset capacity and validation rejects more ("Maximum capacity for this table type is N."). Custom has no upper bound in the form.
- Description (optional notes).
- Over-capacity warning in edit mode when seated guests exceed the new capacity (it warns, it does not block).
- Not in the form: rotation (always inserted as `0`; rotation is canvas-only), position (comes from smart placement), seating sides, color, lock.

Create inserts directly into Supabase `tables` from the browser with `position_x/y` from `initialPosition` (fallback 100,100), `rotation: 0`, `is_custom`. Edit updates `name, capacity, description, shape, width, height, is_custom`.

**Naming.** `shared/tables/nextTableName.ts`: finds the highest existing name matching `/^\s*table\s+(\d{1,4})\s*$/i` and returns `Table {highest + 1}`. Custom names are ignored for counting. Duplicates and pastes use `copyName` (`EventWorkspace.vue:2089`): `"X (Copy)"`, then `"X (Copy 2)"`, and so on. AI import uses `renumberPlanTables` plus `uniqueTableName` (`"Table 3 (2)"`, `EventWorkspace.vue:1786`).

**Bulk add / batch layout.** There is no bulk-add control in the UI (`TableForm.vue` has no quantity field; `FloorplanToolbar.vue` adds one table per click). `shared/floorplan/batchTableLayout.ts` (`layoutBatchTablePositions`) exists but is only called by the MCP server (`server/mcp/floorplanPlacement.ts:113`) and by the unused `'auto'` layout mode of AI import (`shared/floorplan/aiFloorplanImport.ts:1296`). Its algorithm: cell size = `snapToGrid(max(w,h) + 2*padding + TABLE_CHAIR_CLEARANCE_PX)` with defaults padding 20, clearance 48, grid 48; anchor from `findOpenPosition`; columns = `min(count, floor(availableWidth / cell))` (6 max when no room); each cell falls back to `findOpenPosition` when it overlaps or leaves the room.

**Duplicate.** `handleDuplicateSelected` (`EventWorkspace.vue:2098`): clones the selected table or shape, offset +20 px in x and y, name via `copyName`, selects the copy, records a `create` history entry. Guests are not copied. Trigger: Cmd/Ctrl+D. The toolbar dropdown shows a "Tip: Duplicate a selected table with Cmd/Ctrl + D" hint (`FloorplanToolbar.vue:134-150`).

**Copy / paste.** In-app clipboard (`copiedItem`, `EventWorkspace.vue:2155-2259`). Cmd/Ctrl+C snapshots the selected row; the canvas draws a marching-ants outline on the source until the first paste (`FloorplanCanvas.vue:1712-1752`). Cmd/Ctrl+V inserts a new row offset +20 px from the previous paste, so repeated pastes cascade.

**Delete.** `handleDeleteTable` (`EventWorkspace.vue:2867`): confirm dialog; when guests are seated the copy is `Delete "{name}"? Its N guests will go back to unassigned.` The row is deleted; guests fall back to `table_id = null` locally and in the DB (`guests.table_id ... on delete set null`, `supabase/migrations/20240101000000_initial_schema.sql`); the seated guest ids are remembered in `deletedTableGuests` so that undoing the delete re-seats those who are still unassigned (`reseatGuestsOfRestoredTable`, line 2347).

**Lock.** Does not exist (no column, no UI).

**List view.** Toolbar view toggle `floorplan | table` switches to `app/components/tables/TableView.vue`: sortable columns Name, Capacity, Shape/Type, Assigned, Status (`Empty | Partial | Full`), an inline table-type picker per row, expandable assigned-guest rows, guest drag and drop between rows, edit and delete actions. `app/components/tables/TableList.vue` (406 lines) is not referenced by any other file. `TableShapeIcon.vue` and `floorplan/UnassignedGuestsPanel.vue` are 12-line placeholders.

**Details panel.** `TableDetailsPanel.vue`: name, open/over badge, Capacity, Shape, Size, Rotation (read-only label, e.g. `90°`), Edit and Delete buttons, assigned guest list with group chip and Unassign.

### 2B.2 Chairs and seats

There are two independent seat layout engines.

**2D canvas and PDF** use `app/composables/useSeatPositions.ts` (mirrored in `server/utils/floorplanPdf.ts:504-580`). Constants: `seatSize = 16`, `seatOffset = seatSize/2 + 4 = 12` px beyond the table edge, `chairGap = 28` px between chair centers.

- `circle` / `oval`: `capacity` seats evenly spaced on an ellipse with radii `width/2 + offset`, `height/2 + offset`, starting at the top (`-PI/2`) and going clockwise; ovals with aspect > 2 get +8 px offset.
- `rectangle`: chairs on the two LONG sides only, never the ends. Wide tables use top + bottom, tall tables use left + right. `ceil(capacity/2)` on the first side, the rest on the second, grouped around the center at 28 px pitch.
- `square`: top + bottom only, same grouping.
- Missing shape: inferred from aspect ratio (>= 1.4 means rectangle) in `FloorplanCanvas.vue:826-838`.

**Seat rendering on the canvas** (`FloorplanCanvas.vue:843-908`, template 352-358). Seats are plain dots: `SEAT_DOT_RADIUS = 7`; an assigned seat is a white halo of radius 7 with a brand-purple core of radius `ASSIGNED_INNER_RADIUS = 3.25`. Which seats are filled is purely positional: the first N seats are filled where N = guests assigned to the table (`assigned: idx < assigned`). There is no per-seat assignment, so no initials, names, group colors or seat numbers on the canvas. The table body shows the name (13 px bold, 2 lines max) and an `assigned/capacity` counter (10 px).

**`seat_index`.** Not a database column (`guests.Row` has `table_id` only). The only "seat index" is derived in the 3D preview: guests of a table are sorted by name then id and numbered 0..n-1 (`app/composables/useFloorPlan3DAdapter.ts:121-160`), shown as "Seat N" in the 3D table details panel.

**3D chairs** use `app/composables/useChairLayout.ts`: rings around round tables (ring 0 just outside the edge, up to 12 rings) and perimeter rows on all FOUR sides of rectangular tables (up to 6 rows), with phase search to avoid chairs landing on decor shapes. `useSeatDrivenSizing.ts` (`CHAIR_WIDTH_M = 0.45`, `CHAIR_DEPTH_M = 0.45`, `CHAIR_GAP_M = 0.12`, clearance 0.10 m) grows a 3D table until all seats fit in one ring or row; `useLayoutExpansion.ts` spreads items apart (max factor 3.0, buffer 0.35 m). This is why the 3D view carries a "Preview is not to exact scale" badge. Note the 3D chair rule (all four sides) differs from the 2D rule (long sides only).

**Guest drop feedback.** HTML5 drag from the guest sidebar onto the canvas: `findTableAtPoint` uses the table's unrotated bounding box; `checkGuestDrop` rejects `already-assigned` and `full` (`app/utils/guestDropTarget.ts`). Success plays a glow, seat pop and ripple (`useFloorplanDropAnimation.ts`); failure shakes the table and toasts `Table "X" is full`.

### 2B.3 Canvas

**Tech.** Konva via vue-konva (`v-stage`, `v-layer`, `v-group`, `v-transformer`), lazy-loaded (`FloorplanCanvas.vue:651-681`). One stage with a world layer (rooms, shapes, tables, transformer) and a non-listening overlay layer (guides, halos, peer selection rings, drop glow). A separate HTML `<canvas>` behind the stage draws the grid in screen space. Render order is fixed: rooms, then shapes, then tables.

Note: `.cursor/rules/050-floorplan-and-dnd.mdc` is stale. It describes CSS-transform rendering, `TableOval` components and Liveblocks; the code uses Konva and Supabase presence.

**Units and coordinates.** World pixels at 24 px per foot; `position_x/y` are top-left corners; Konva groups are positioned at centers and rotate about the center. Defaults when a row has no size: `DEFAULT_TABLE_DIM = 120`, `DEFAULT_SHAPE_DIM = 100`. The canvas itself is unbounded; rooms are optional rectangles on it.

**Grid** (`FloorplanCanvas.vue:720-725, 2643-2760`; `EventWorkspace.vue:896-995`).

- Settings object `{ showGrid, snapToGrid, gridSpacing, showRoomBoundary }`, defaults `false, false, 48, true`.
- Stored in `localStorage` per event and per browser under `floorplan-grid-v2-{eventId}` (not in the database, not synced to collaborators or devices). Legacy spacings are migrated `20->24, 40->48, 50->48, 100->120`.
- Spacing options (`FloorplanSettings.vue`, script line 455): Small 1 ft (24), Standard 2 ft (48), Medium 3 ft (72), Large 5 ft (120).
- With `showGrid` off the background is a dot matrix at the grid pitch; with it on, minor lines plus a major line every 5th cell. Minor lines fade out between 24 and 16 screen px.

**Snapping.**

- Grid snap: `snapToGridValue` rounds the dragged top-left to the spacing when `snapToGrid` is on.
- Alignment guides (`app/composables/useAlignmentGuides.ts`): guide types `center-x, center-y, left, right, top, bottom` against every other table and shape (rotation-aware visual bounding boxes) and against each room's center lines. Engage threshold 6 SCREEN px (divided by zoom), break threshold 2x (hysteresis). Alignment snap overrides grid snap.
- Holding Alt disables both grid and alignment snapping for the drag (`isAltHeld`).
- Rooms being dragged snap to other rooms' walls within `ROOM_SNAP_SCREEN_PX = 10` (flush and aligned edges, `snapRoomToRooms`).

**Collision detection** (`useCollisionDetection.ts`): AABB quick reject then SAT for rotated rectangles. It only draws a red halo on the dragged item; it never blocks placement ("planners may intentionally overlap").

**Zoom and pan.**

- Range `MIN_SCALE = 0.1` to `MAX_SCALE = 5`.
- Wheel: factor `ZOOM_STEP = 1.1` anchored at the cursor. If the host page scrolls (marketing demo embed), wheel zoom requires Ctrl/Cmd and a hint "Hold Ctrl/⌘ and scroll to zoom" flashes for 1.8 s. Trackpad pinch arrives as ctrl+wheel and works.
- Buttons (floating toolbar at the canvas top-right): zoom out (x0.8), percentage readout, zoom in (x1.2), Fit all (`EventWorkspace.vue:1997-2046`). Fit uses 60 px padding, includes rooms, and never zooms past 100%.
- `handleZoomToSelection` exists (caps at 200%, floor 50%) but no button or active shortcut triggers it.
- Pan: drag empty stage space (`draggable: true` on the stage). Clicking empty space deselects.
- Touch pinch-to-zoom: not implemented. The stage only wires `@touchstart`, `@tap`, `@dbltap`; there is no two-finger handler anywhere in `app/components/floorplan/`.

**Selection.** Single selection only: `selectedTableId` or `selectedShapeId`, mutually exclusive. No multi-select, shift-click, marquee or group move (grep for marquee / multi-select in `app/components/floorplan` and `EventWorkspace.vue` returns nothing). Click or tap selects; double-click or double-tap opens the edit form (editors only).

**Rotate and resize** (`FloorplanCanvas.vue:2095-2345`). Konva Transformer with `rotationSnaps` every 15 degrees (24 snaps), `rotationSnapTolerance: 5`, `anchorSize: 8`, `rotateAnchorOffset: 24`, `flipEnabled: false`. Free rotation between snaps is allowed and stored as a whole degree 0..359.

- Tables: rotate only (`resizeEnabled: false`); rotation disabled for `circle`. Tables are resized only through the form.
- Shapes: rotate and resize with 8 anchors (4 corner anchors with locked ratio for `circle`). Minimum size 24 px (1 ft) per side.

**Keyboard shortcuts.** The composable `app/composables/useFloorplanKeyboard.ts` documents a rich set (arrow nudge by 1 px or one grid unit, Shift+arrow x5, Delete, Cmd+Z, Cmd+Shift+Z, Cmd+D, Cmd+A, Escape, `0` = 100%, `1` = fit, `2` = zoom to selection, `G` = toggle grid, Cmd +/-), but it is dead code: nothing imports it. The shortcuts that actually work are in `EventWorkspace.vue:1916-1986` and `FloorplanCanvas.vue:1261-1266`:

| Keys | Action |
|---|---|
| Cmd/Ctrl+Z | Undo |
| Cmd/Ctrl+Shift+Z, Cmd/Ctrl+Y | Redo |
| Cmd/Ctrl+D | Duplicate selected table or shape |
| Cmd/Ctrl+C / Cmd/Ctrl+V | Copy / paste selected table or shape |
| Delete, Backspace | Delete selected (with confirm) |
| Escape | Leave arrange-rooms mode |
| Alt (held while dragging) | Bypass snapping |

All are suppressed while typing, while any dialog or menu is open, in list view, and (for editing keys) while the 3D preview is open or the user is a viewer. 3D preview has its own keys (2B.9).

**Undo / redo** (`useFloorplanHistory.ts`, `EventWorkspace.vue:731, 2271-2455`). Session-local stack, `maxHistory: 50`, cleared on reload. Entry types `move | resize | rotate | create | delete | update` on `table | shape | room`. Actually recorded: table and shape move, rotate, create (form, duplicate, paste, AI import), delete; room move (one entry that carries its contents). Not recorded: guest assignment, table or shape edits via the form, shape resize as a distinct entry (`handleShapeMoved`, line 2623, persists the new width and height but records only a `move`, so undo restores position and not size; `recordResize` is never called), room create / edit / delete, template load. Safety rule: undoing a table create (or redoing a delete) is refused when guests are seated there. There are no visible undo/redo buttons; keyboard only.

**Read-only mode.** `canEdit = false` (viewer share role): nodes are not draggable, no transformer, no double-click edit, guest drops ignored, Add Table / Import Plan / Add Shapes / Edit Event hidden, selection still works and shows a passive outline. Export and QR remain available.

**Collaboration overlays.** Live cursors with names and peer selection rings are drawn when presence is enabled (covered by the collaboration section).

### 2B.4 Rooms

**Storage.** Table `floorplan_rooms` (`supabase/migrations/20260131000000_floorplan_rooms.sql`): `id, event_id, name (default 'Main Room'), width_ft (default 50), height_ft (default 80), position_x, position_y (px), color, sort_order, created_at, updated_at`. Multiple rooms per event are supported and there is no count limit in code. Rooms are rectangles only. `color` is vestigial (`20260807120000_remove_room_colors.sql`; the canvas always uses the theme wash, `FloorplanCanvas.vue:992-994`).

**Legacy fallback.** If an event has no room rows but has `events.room_width_ft / room_height_ft`, the editor shows a synthetic room with id `legacy-room` at the origin that cannot be moved (`EventWorkspace.vue:1000-1031`).

**Membership is geometric.** Tables and shapes have no `room_id`. An item belongs to the room that contains its center; with overlapping rooms the first room in `sort_order` wins; anything else goes to `OUTSIDE_ROOMS_ID = '__outside__'` ("Outside any room") (`shared/floorplan/roomPartition.ts`). The same rule drives room delete, room move and export.

**UI** (Room tab of `FloorplanSettings.vue`). Add room: name, Width (ft), Length (ft) (`min 1, step 1`, placeholders 50 and 80), and placement `Right of last | Below last | Exact spot` (from-left / from-top in feet). Auto placement leaves a gap of `ROOM_AUTO_GAP_PX = 48` (2 ft), rounded to the grid (`shared/floorplan/roomArrangement.ts:47, 102`). Edit room: name, size, position. Delete room: asks whether to also delete the tables and shapes inside. Overlap warning text is shown per room.

**Arrange rooms mode** (canvas toolbar "Arrange rooms" button, shown to editors when at least one room exists; settings shows a shortcut once there are 2+). Rooms become draggable, tables and shapes go inert, a badge shows name, size and position in feet, and everything inside moves with the room on drop (`planRoomMove`). The move is one undo step. Escape or the Done pill exits.

**Switching.** There is no room switcher or per-room view. All rooms live on one canvas and are reached by pan / zoom; "Fit all" frames the whole venue. Room outlines can be hidden with `showRoomBoundary`.

### 2B.5 Decor shapes

**Storage.** Table `shapes`: `id, event_id, name, type (shape_type enum), width, height (px, DB default 120), position_x, position_y, rotation, description, created_at, updated_at`. Enum `shape_type = "circle" | "rectangle" | "square" | "oval"`. There is no kind/category column, no color, no z-order.

**So "dance floor", "stage", "bar" are just names.** A shape is a geometric primitive with a free-text name; any emoji in the name is rendered as a large icon above the label (`shapeEmoji`, `FloorplanCanvas.vue:1000-1082`). There is no preset palette of fixture types in the manual UI.

**ShapeForm** (`app/components/shapes/ShapeForm.vue`): Name (required), "use icon" toggle with 20 quick emoji (🎉 ✨ 🎈 ❤️ 💍 💐 🥂 🍾 🎂 ⭐ 📍 🎵 🎁 ✅ 🌸 🌿 🪑 🍽️ 🕯️ 🪩) plus a full emoji-mart picker, Type (Circle, Rectangle, Square, Oval; default Square), Diameter (circle) or Width and Height in feet (`MIN_FT = 1`, `MAX_FT = 100`), Description. Default sizes: rectangle / oval 180 x 96 px, others 120 x 120 px. Rotation is canvas-only. Delete is available from the form and the panel.

**ShapeDetailsPanel**: name, type, position, rotation, size, last updated, description, Edit, Delete.

**AI-import fixture kinds.** Only the AI import knows semantic kinds: `FIXTURE_KINDS = dance_floor, stage, bar, buffet, cake_table, dj_booth, gift_table, head_table, column, other` with labels Dance Floor, Stage, Bar, Buffet, Cake Table, DJ Booth, Gift Table, Head Table, Column, Fixture (`shared/floorplan/aiFloorplanImport.ts:23-204`). On apply they collapse to a plain shape whose `name` is that label, so the kind is not persisted. A head table detected by the AI is therefore imported as a decor shape, not a seatable table, unless the extractor classified it as a table.

**Toolbar note.** The "Add Shapes" button is `hidden md:inline-flex`, so shapes cannot be added from a phone-width layout (`FloorplanToolbar.vue:168-183`).

### 2B.6 Templates

`app/composables/useFloorplanTemplates.ts`, Templates tab of `FloorplanSettings.vue` (owner only).

- User-saved templates only. There are no built-in or starter layouts anywhere in the web code (grep for starter / preset layout found nothing; `EventStarterPanel.vue` is a five-button quick-action strip: set up room, import plan, add table, import guests, export/print).
- Stored per user (not per event) in table `floorplan_templates`: `id, user_id, name, tables_json, rooms_json, shapes_json, room_width_ft, room_height_ft` (last two are legacy single-room fields).
- Save Layout: name, or overwrite an existing template. Captures every table (`name, shape, capacity, width, height, position_x, position_y, rotation, description, is_custom`), room (`name, width_ft, height_ft, position_x, position_y, sort_order`) and shape (`name, type, width, height, position_x, position_y, rotation, description`). Guests are not included.
- Load Layout: confirm "Loading a template will replace all current tables, shapes and rooms. Continue?", then `handleLoadTemplate` (`EventWorkspace.vue:2715-2819`) deletes all tables and shapes, deletes rooms only when the template has rooms, and inserts the template rows. Seated guests become unassigned. The load is not undoable.
- Delete template with confirm. No plan gating and no template count limit in code.

### 2B.7 Smart placement

`shared/floorplan/smartPlacement.ts`, `findOpenPosition`. Defaults `DEFAULT_PLACEMENT_GRID_SPACING = 48`, `DEFAULT_PLACEMENT_PADDING = 20`, `TABLE_CHAIR_CLEARANCE_PX = 48`.

1. Empty canvas: center of the room, or (100, 100) with no room.
2. Otherwise start at the viewport center (or room center), clamped into the room.
3. If occupied, walk square rings outward in grid steps up to `max(room w, room h)` (1000 px without a room).
4. Then a row / column scan of the room.
5. Last resort: one step diagonally from the last item.

The editor (`newTablePosition`, `EventWorkspace.vue:2466-2519`) targets the room under the viewport center, else the first room, uses a fixed 120 x 120 footprint regardless of the chosen table type, considers both tables and shapes as obstacles, and only snaps to the grid when snap is enabled. New shapes reuse the same position.

### 2B.8 AI floor-plan import

**Entry points.** Toolbar "Import Plan" (floor plan view, editors, never in demo mode) and the starter panel. Modal: `app/components/floorplan/FloorplanAiImportModal.vue`.

**Steps.**

1. Gate. Sample event: "AI import works on your own event". Not entitled: "Available on paid plans".
2. Upload: drop zone or file picker, `accept="image/png,image/jpeg,image/webp,application/pdf"`, copy "PNG, JPEG, WebP, or PDF · up to 25 MB · photos, scans, and exports from Prismm, AllSeated, or Social Tables".
3. Browser-side preparation (`app/utils/floorplanFilePrep.ts`, `shared/floorplan/imagePrep.ts`): source limit `PLAN_SOURCE_MAX_BYTES = 25 MB`; every file is rasterized in the browser (PDF pages via pdf.js, images via canvas with EXIF rotation baked in) to a long side of at most `PLAN_IMAGE_MAX_LONG_SIDE_PX = 2400`; encoded down a PNG/JPEG ladder until under `PLAN_UPLOAD_BUDGET_BYTES = 3.5 MB`. Multi-page PDFs show thumbnails of up to `PLAN_PDF_MAX_PAGES = 12` pages and the user picks one.
4. Analyze: POST multipart to `/api/events/{eventId}/floorplan/ai-import` with rotating status phrases ("Tracing the walls…", "Counting chairs around every table…").
5. Review: SVG vector preview of room, fixtures and tables with capacities; summary (room name, W x H ft, table count, seat count, fixture summary); notices for digital exports, written dimensions, seating tally match or mismatch, crossed-out tables excluded, no tables detected, no scale reference, low confidence (`confidence < 0.6`). Actions: "Use a different image" or apply. The review is read-only: no per-item editing, and only the as-drawn (`mode: 'detected'`) arrangement is offered.
6. Apply (`handleAiFloorplanApply`, `EventWorkspace.vue:1698-1783`): additive. A new room is created to the right of all existing rooms (gap 48 px) unless `plan.room` is null (no measurable scale); shapes then tables are bulk-inserted offset by that room origin; tables are renumbered after existing "Table N" names; every insert is recorded for undo; the canvas zooms to fit.

**Server pipeline** (`server/api/events/[eventId]/floorplan/ai-import.post.ts`, `server/utils/floorplan/aiFloorplanExtractor.ts`).

- Auth: Supabase cookie session; event access via RLS (404 otherwise).
- Entitlement: `getImportEntitlement(...).aiImport` (subscription OR an Event Pass on the event). 403 `plan_no_ai`.
- Pass lifetime cap when the pass is what pays: Standard 20, Premium 50 AI imports per event, shared with AI guest import (`passMaxAiImportsPerEvent`, `shared/billing/plans.ts:588`). 403 `pass_ai_cap_reached`. Incremented via RPC `increment_pass_ai_imports` only for non-cached analyses.
- Hourly rate limit shared with guest import: `maxAttemptsPerHour` 10 (Essentials `basic`, Standard pass), 25 (Signature `pro`, Premium pass), 50 (Pro `elite`). 429.
- File checks: `MAX_FILE_SIZE = 4 MB` (Vercel body cap is 4.5 MB), types PNG / JPEG / WebP / PDF, PDFs over 8 pages rejected.
- Model: `gpt-5.6-sol` by default (`FLOORPLAN_AI_MODEL`), called through the Vercel AI Gateway with the AI SDK, `temperature: 0`, `maxOutputTokens: 8000`, image detail high. `CONSENSUS_RUNS = 5` parallel runs (env-clamped 1..7) reconciled by spatial majority vote (`reconcileExtractions`). `EXTRACTOR_PROMPT_VERSION = 10`. Results cached in memory by `model:version:sha256(image)` (100 entries).
- The model reports pixels only. Extracted schema: `room_name`, `room_bbox_px`, `scale_bar`, `written_dimensions`, `source_kind (photo | scan | digital)`, `stated_table_sizes`, `fixtures[]` (kind, shape, center, size, rotation, label, chair_count), `tables[]` (shape, center, size, rotation, label, capacity, chair_count, crossed_out), `seating_tally`, `confidence`, `notes`. Shared code converts to feet using `scale_source = room_dimensions | scale_bar | round_table_prior | banquet_table_prior | assumed`, snaps rotations to 15 degrees, matches tables to presets, and clamps: room 8..400 ft, `MAX_TABLES = 80`, `MAX_FIXTURES = 40`, table 1.5..40 ft, capacity max 24.
- Every attempt is logged to `floorplan_import_attempts` (service-role only): outcome `ok | no_entitlement | pass_cap | rate_limited | bad_file | too_large | extraction_failed`, media type, bytes, tables, fixtures, seats, confidence, scale source, source kind, model, cached, duration, error.
- Response: `{ extraction, cached, model }`. The browser builds the plan itself with `buildPlanFromExtraction`.

**Nuxt endpoint vs Supabase edge function `ai-import-floorplan`.**

| Aspect | Nuxt `/api/events/:id/floorplan/ai-import` | Edge function `supabase/functions/ai-import-floorplan` |
|---|---|---|
| Client | Web | iOS |
| Auth | Supabase cookie session | Bearer JWT (`requireUser`) |
| Request | multipart file | JSON `{ eventId, fileBase64, filename?, contentType? }` |
| Size limit | 4 MB (client pre-shrinks to 3.5 MB) | 10 MB decoded, no client prep contract |
| Response | raw `extraction` + `cached, model`; client builds plan | built `plan { room, shapes, tables }` plus `confidence, scaleSource, notes, roomName, roomWidthFt, roomHeightFt, tallyStatus, tallyNote, crossedOutCount, seatCount` |
| Entitlement order | merged entitlement; pass cap applies only when the subscription does not grant AI | pass checked first: an active Standard/Premium pass always consumes the pass budget even if the caller also has a subscription |
| Rate limiter | `createAiImportRateLimiter` | RPC `consume_rate_limit`, bucket `ai-import:{userId}` |
| Attempt log | writes `floorplan_import_attempts` | does not write that table (logs only) |
| Geometry code | `shared/floorplan/*` | vendored copies in `lib/shared/` via `sync-shared.sh` |
| Model, runs, prompt version | `gpt-5.6-sol`, 5, v10 | same |

`scripts/floorplan-eval/make-fixture.ts` generates a synthetic Prismm-style PDF/PNG with ground truth JSON for scoring the extractor.

### 2B.9 3D view

`app/components/floorplan3d/FloorPlan3DViewer.vue` (1624 lines), opened by the cube button in the canvas toolbar. It is a full-screen, read-only three.js modal built from a frozen snapshot of tables, shapes and guests (`open3DPreview`, `EventWorkspace.vue:1482`); the snapshot refreshes when the store changes.

- Rendering: three.js with `OrbitControls` (`minDistance 1`, `maxDistance 120`, polar limit just above the floor), instanced chairs (`useInstancedChairs.ts`), soft shadows, procedural floor, SSAO + outline + SMAA post-processing, light and dark themes.
- Header: Reset View, Top View, Close; dev-only Debug toggle.
- Floating controls: Hotspots list (`HotspotList.vue`, drawer on desktop, bottom sheet on mobile), Show/Hide Labels, Guest Labels On/Off, Performance Mode Low/High.
- Projected label pills over every table (`name` + `assigned/seats`) and every shape; clicking one flies the camera there (`useCameraFlyTo.ts`).
- Global search (`GlobalSearch.vue`, placeholder "Search guests, tables, objects…") across guests, tables and shapes; selecting a guest flies to the table and pulses the seat.
- Table details panel (`floorplan3d/TableDetailsPanel.vue`): seats, assigned, open, position label, guest list with derived "Seat N".
- Keys: Escape (clear selection, then close), R (reset), T (top view), L (toggle labels).
- Mobile: supported; Reset and Top quick buttons at the bottom and a bottom-sheet hotspot list.
- Plan gating: none. `open3DPreview` has no entitlement check.
- Editing: none. Nothing can be moved or assigned in 3D.
- Scale: uses `pxPerMeter: 100` (not the 24 px/ft scale) plus seat-driven table growth and layout expansion, hence the permanent "Preview is not to exact scale" badge.

### 2B.10 Floor-plan export

**UI.** `app/components/floorplan/FloorplanExportModal.vue` ("Export & Print Floor Plan"), opened from the toolbar download icon (floor plan view), the phone menu and the starter panel.

- Format: PDF only. No PNG, no direct print dialog.
- Options: room picker (per-room switches with Select all / none, shown when the plan has rooms), "A separate page for each room" (default on), include guest list (default off).
- Preview: with rooms, a live to-scale schematic of each page (`FloorplanSchematic.vue`) with a page stepper; without rooms, a PNG snapshot of the canvas from `captureExportImage` (forced light theme, 56 px padding, pixel ratio up to 3, long side capped near 3200 px). The snapshot is preview only and is not uploaded.
- No page size, orientation, legend, per-table pages, seat-number or name-on-seat options.
- Download: POST `/api/events/{eventId}/floorplan/export.pdf` with body `{ includeGuestList, roomIds, separateRoomPages }`, 60 s timeout, cancel aborts.

**Server** (`export.pdf.post.ts`, `server/utils/floorplanExport.ts`, `floorplanExportPages.ts`, `floorplanPdf.ts`).

- Auth mode: cookie session only (`serverSupabaseUser` / `serverSupabaseClient`; the client forwards `useRequestHeaders(['cookie'])`). No Bearer-token path exists in the handler or in `server/middleware/`, so a native client cannot call it with a JWT.
- Gate: `getEventEntitlement(...).exportPrint`, 403 otherwise. In `shared/billing/plans.ts` `exportPrint` is `true` on every subscription tier and every pass definition, so the gate is effectively open to any account that can open the event. The modal still carries an "Available on paid plans" state and a sample-event message ("Exports come with your own event"), and the anonymous demo intercepts export with a sign-up prompt (`openExportModal`, `EventWorkspace.vue:1583`).
- Rendering: pdfkit, vector, drawn from DB geometry. Floor plan sheets are A4 landscape with 24 pt margins: poster frame, event title, date, location, optional room title, rooms with dashed outline and name, shapes with labels, tables with a top-down chair glyph per seat (same long-sides rule as the canvas, all chairs drawn empty) and the table name only. Emoji in names are replaced with words.
- Guest list (optional): A4 portrait pages after each floor plan sheet listing each table on that page with its guests; guests with no table appear once at the end under "Not yet seated".
- Paging: one page per selected room when `separateRoomPages` is on (each at its own scale), otherwise one combined sheet. Items outside every room form their own "Outside any room" group. An empty selection returns 400 "Select at least one room to export."
- Filename: `floorplan_{event}[_{room}]_{YYYY-MM-DD}.pdf`.

### 2B.11 FloorplanToolbar and FloorplanSettings

**Top toolbar** (`app/components/floorplan/FloorplanToolbar.vue`), left to right:

| Control | Visibility | Action |
|---|---|---|
| Toggle Guest List | `lg` to below `xl` | opens left sidebar |
| Toggle Table Details | when something is selected, below `xl` | opens right panel |
| Event name chip | wide containers | display only |
| View toggle: Floor Plan / List | always | `currentView = 'floorplan' | 'table'` |
| Add Table dropdown | editors | 7 presets + Custom, duplicate tip |
| Import Plan | editors, floor plan view, not demo | AI import modal |
| Add Shapes | editors, floor plan view, `md` and up | shape form |
| Collaborators strip / upgrade nudge | slot | presence avatars |
| Edit Event | editors | edit modal |
| Export / Print Floor Plan | floor plan view | export modal |
| QR Code | always | share modal |
| Collaborators | always | invite modal |
| Delete Event | owner | delete flow |

**On-canvas toolbar** (`FloorplanCanvas.vue:28-114`, floating top-right): Toggle grid lines; Snap to grid (title "hold Alt to bypass"); 3D preview; Canvas settings; Arrange rooms (editors with rooms); Zoom out; zoom percentage; Zoom in; Fit all. Plus the transient zoom hint and the arrange-rooms banner with Done.

**FloorplanSettings modal** (`app/components/floorplan/FloorplanSettings.vue`), tabs in this order:

- Templates (owner only): Save Layout (name, optional overwrite target), Load Layout list (tables / shapes / rooms counts, Load, Delete).
- Room: room list with edit and delete, Add Room form with placement options, Arrange rooms shortcut, grid-multiple tip, overlap warnings.
- Grid: Show Grid toggle, Snap to Grid toggle, Grid Spacing select (1, 2, 3, 5 ft), Show Room Boundary toggle (only when rooms exist), "Apply Grid Settings" button.

### 2B.12 Theme

`app/floorplan/theme.ts`, `getFloorPlan2DTheme('light' | 'dark')`, driven by the global color mode. Exports always force light.

| Token | Light | Dark ("blueprint") |
|---|---|---|
| background | `#f8fafc` | `#0a1628` |
| roomFillFallback | `#E5E7EB` | `rgba(255,255,255,0.03)` |
| roomStroke | `rgba(100,116,139,0.55)` | `rgba(255,255,255,0.65)` |
| roomLabel | `#475569` | `rgba(255,255,255,0.78)` |
| tableFill | `#ffffff` | `#152139` |
| tableStroke | `#cbd5e1` | `rgba(255,255,255,0.75)` |
| tableLabel | `#0f172a` | `rgba(255,255,255,0.95)` |
| tableSubLabel | `#64748b` | `rgba(255,255,255,0.65)` |
| shapeFill | `#ffffff` | `#11203a` |
| shapeStroke | `#94a3b8` | `rgba(255,255,255,0.55)` |
| shapeLabel | `#334155` | `rgba(255,255,255,0.82)` |
| chairEmptyFill | `#f1f5f9` | `transparent` |
| chairEmptyStroke | `rgba(67,32,79,0.5)` | `rgba(255,255,255,0.75)` |
| chairAssignedFill | `rgba(67,32,79,0.85)` | `rgba(205,168,230,0.85)` |
| chairAssignedStroke | `rgba(67,32,79,0.95)` | `rgba(205,168,230,0.95)` |
| selectionStroke | `#43204f` | `#CDA8E6` |
| alignmentGuide | `#db2777` | `#f472b6` |
| collisionStroke | `#dc2626` | `#f87171` |

Grid colors are inline in `drawGrid`: light dots `rgba(148,163,184,a)`, major lines `rgba(100,116,139,0.3)`; dark dots white at `a*0.6`, major lines `rgba(255,255,255,0.32)`. The same file holds `floorPlan3DThemeLight / Dark` (scene background `#f8fafc` / `#0b1220`, assigned chair `#a78bfa`, outline `#3b82f6` / `#60a5fa`). `app/floorplan3d/theme.ts` re-exports these.

### 2B.13 Mobile and touch behaviour

- Below `md` (768 px) the workspace shows two tabs, Guests and Tables, plus a QR button and a "More event actions" menu (`EventWorkspace.vue:4-80`). Menu items: floor plan, export, edit (editors), invite, delete (owner).
- The Tables tab defaults to `MobileTablesView.vue`: an "Add table" button (editors) and a simple list of table cards (`name`, `Seats: N · Assigned: M`, editing-presence badge). Tapping a card selects the table, which opens the details drawer (`TableDetailsPanel`) below 1024 px.
- The canvas is still reachable on phones: the menu's floor plan action sets `showMobileFloorPlan = true`, shows the full toolbar and canvas with a "Back to tables" bar, and runs fit-to-view. There is no "use a desktop" message anywhere.
- Touch on the canvas: the container is `touch-none`; Konva gives one-finger pan on empty space, drag to move tables and shapes, tap to select, double-tap to edit, and transformer handles (8 px anchors) for rotate / resize. Zoom on touch is by the +/- and Fit buttons only (no pinch handler).
- Phone-width gaps: Add Shapes is hidden below `md`. Guest-to-table assignment on the canvas relies on HTML5 drag events from the guest sidebar (`@drop="handleHtmlDrop"`), and on phones the guest list and the canvas are separate tabs that are never on screen together, so canvas drop is not reachable there; phones assign through the guest sidebar's own assign actions (`@assign-guests`, `EventWorkspace.vue:131`).
- The 3D preview and the export modal both work at phone width (see 2B.9 and 2B.10).

### 2B.14 Parity checklist for a native client

| Capability | Web status | Where |
|---|---|---|
| 7 preset table types + custom (circle / square / rectangle) | yes | `shared/tables/tableTypes.ts` |
| Oval tables | renderable, not creatable in UI | enum + `useSeatPositions.ts` |
| 24 px = 1 ft world scale | yes | `PIXELS_PER_FOOT` |
| Table rotation, 15 degree snaps, not for rounds | yes, canvas handle only | `FloorplanCanvas.vue:2126-2345` |
| Table resize on canvas | no (form only) | same |
| Shape resize + rotate on canvas | yes, min 1 ft | same |
| Grid 1/2/3/5 ft, snap, Alt bypass | yes, per-browser localStorage | `EventWorkspace.vue:896-995` |
| Alignment guides + room-center snap | yes, 6 screen px | `useAlignmentGuides.ts` |
| Collision halo (non-blocking) | yes | `useCollisionDetection.ts` |
| Zoom 10% to 500%, fit, wheel | yes | `FloorplanCanvas.vue:734-736` |
| Undo / redo, depth 50 | yes, keyboard only, partial coverage | `useFloorplanHistory.ts` |
| Duplicate, copy / paste | yes, single item | `EventWorkspace.vue:2098-2259` |
| Multi-select / marquee | no | n/a |
| Multiple rooms, arrange mode, wall snapping | yes | `roomArrangement.ts` |
| User templates (tables + rooms + shapes) | yes, owner only, per user | `useFloorplanTemplates.ts` |
| Built-in starter layouts | no | n/a |
| AI plan import, 5-run consensus | yes | 2B.8 |
| 3D preview | yes, ungated, read-only | 2B.9 |
| PDF export, room selection, guest list | yes, A4 only, cookie auth | 2B.10 |
| Seat-level assignment | no | n/a |


---

## 3. Data model (Supabase)

Scope and method: all 88 files in `supabase/migrations/*.sql` were read in timestamp order, plus `shared/types/database.types.ts` (generated types), `shared/types/domain.ts`, `app/types/*`, `supabase/seed_floorplan_test_event.sql`, `supabase/functions/*`, `.cursor/rules/040-supabase-and-data.mdc`, and a grep of `app/`, `server/`, `shared/`, `supabase/functions/`, `scripts/` for `.from('…')` and `.rpc('…')`. No database was queried, so "live" state is inferred from migrations plus the generated types. All paths are relative to the snapshot root. Migrations are cited by filename (abbreviated to the timestamp where unambiguous) with `:line`.

Conventions: "types" = `shared/types/database.types.ts`. `app/types/database.types.ts` is a one-line re-export of it. `shared/types/domain.ts` is a stale hand-written sketch (`Guest.first_name/last_name/rsvp_status`, `Table.shape: 'round'|…`, `Event.user_id`) that matches no table and is imported by nothing (grep for `types/domain` in `app server shared tests` returns no hits).

### 3.0 Headline findings

1. **Schema drift, types ahead of migrations.** The types file contains 7 tables and 6 columns that no migration creates: `apple_notification_log`, `partners`, `partner_users`, `partner_invitations`, `partner_acquisitions`, `bounty_payouts`, `referrals`; `users.referral_code`, `users.referred_by`; `subscriptions.provider`, `subscriptions.apple_original_transaction_id`, `subscriptions.apple_product_id`, `subscriptions.apple_environment`. None of the 7 tables is touched by any `.from()` in web code.
2. **Schema drift, migrations ahead of types.** Four tables created by migrations are absent from the types: `event_pass_payments`, `event_pass_checkout_reservations` (20260822100000), `floorplan_import_attempts` (20260902120000), `guest_lookup_activity` (20261123120000). So are 3 `stripe_events` columns and 15 functions (list in 3.3). Web code reaches them through `as any` casts (for example `server/api/events/[eventId]/scan-activity.get.ts:27` comments "The table is newer than the generated types").
3. **Invitation writes are RPC-only since 2026-08-22.** `20260822100000:414-418` drops the owner INSERT policy on `event_invitations` and runs `revoke insert, update on table public.event_invitations from anon, authenticated`. Any direct-to-Supabase client must use `create_event_invitation_enforced` / `revoke_event_invitation_enforced` / `accept_event_invitation`, which now also enforce collaborator caps in SQL.
4. **Guest caps for real events are not enforced in the database.** The only guest-count trigger is the sample-event cap (30). Pass/plan guest caps live in `server/api/guests.post.ts:66-133` and `shared/billing/plans.ts`. A direct PostgREST insert into `guests` is limited only by RLS.
5. **Event creation is paywalled in the database** (`events_creation_entitlement` trigger), with the entitlement order changed on 2026-08-06 (subscription first, then pass claim, then `legacy_free`).
6. **New since August:** `events.show_tablemates` (owner-only via trigger), `guest_lookup_activity` + `record_guest_lookup`, `floorplan_templates.shapes_json`, `floorplan_import_attempts`, `swap_event_pass`, `users.analytics_consent(_at)`, room `color` retired, accent/apostrophe-insensitive QR guest search.
7. **Names that do not exist anywhere in the snapshot:** `assigned_seating`, `show_seat_numbers`, any persisted `seat_index`, any grid/snap column, any QR template/sign-settings column, any RSVP column, any children column, any chatgpt/mcp "usage" table.

### 3.1 Table catalog

No views exist (`Views: { [_ in never]: never }`, types:2070; no `create view` in any migration). All tables are in schema `public`, all have RLS enabled.

#### 3.1.1 Core planning tables

**`users`** (profile row, one per `auth.users` row; created by trigger `on_auth_user_created`)

| Column | Type | Null / default | Migration | Notes |
|---|---|---|---|---|
| `id` | uuid PK, FK `auth.users` on delete cascade | not null | 20240101000000:9 | |
| `full_name` | text | null | 20240101000000:10 | from `raw_user_meta_data->>'full_name'` |
| `subscription_tier` | `subscription_tier` | default `'free'` | 20240101000000:11 | mirrored from `subscriptions` by trigger |
| `subscription_status` | `subscription_status` | default `'active'` | 20240101000000:12 | mirrored |
| `stripe_customer_id` | text | null | 20240101000000:13 | legacy; superseded by `stripe_customers` |
| `created_at`, `updated_at` | timestamptz | default `now()` | 20240101000000:14-15 | no update trigger |
| `email_verified_at` | timestamptz | default null | 20251208020000:2 | app-level verification flag |
| `gclid`, `gbraid`, `wbraid`, `ga_client_id`, `ga_session_id`, `utm_source`, `utm_medium`, `utm_campaign`, `utm_term`, `utm_content`, `landing_path`, `landing_referrer` | text | null | 20260523000000:16-27 | signup attribution |
| `attribution_captured_at`, `signup_conversion_fired_at` | timestamptz | null | 20260523000000:28-31 | |
| `legacy_free` | boolean | not null default false; backfilled `true` for all rows existing at migration time | 20260530010000:9-15 | grandfather flag |
| `sample_event_provisioned_at` | timestamptz | null | 20260704120000:23-24 | once-ever sample marker |
| `is_owner` | boolean | default false (nullable) | 20260718170000:10-11 | app-owner admin flag; migration notes it existed on staging out-of-band first |
| `analytics_consent` | boolean | null = never answered | 20260810230735:14-16 | |
| `analytics_consent_at` | timestamptz | null | 20260810230735:14-16 | |
| `referral_code` | text | null | **types only** (types:1970) | no migration |
| `referred_by` | uuid FK `users` (`users_referred_by_fkey`) | null | **types only** (types:1971) | no migration; `prevent_referred_by_change()` trigger function is referenced at 20260523130000:70-73 but never created in the repo |

**`events`**

| Column | Type | Null / default | Migration |
|---|---|---|---|
| `id` | uuid PK | default `gen_random_uuid()` | 20240101000000:20 |
| `owner_id` | uuid FK `users` cascade | not null, default `auth.uid()` | 20240101000000:21; default added 20241121000100:2-3 |
| `name` | text | not null | 20240101000000:22 |
| `description`, `location` | text | null | 20240101000000:23,25 |
| `date` | timestamptz | null | 20240101000000:24 |
| `slug` | text unique | null | 20240101000000:26 |
| `qr_code_token` | text unique | default `encode(gen_random_bytes(12), 'hex')` (24 hex chars) | 20240101000000:27 |
| `created_at`, `updated_at` | timestamptz | default `now()` | 20240101000000:28-29 |
| `room_width_ft`, `room_height_ft` | float | null (legacy single-room size) | 20260130000000:2-4 |
| `is_sample` | boolean | not null default false | 20260704120000:11-12 |
| `show_tablemates` | boolean | not null default false | 20261123120000:16-17 |

Indexes: unique partial `events_one_sample_per_owner (owner_id) where is_sample` (20260704120000:17-19); `events_owner_id_idx` (20260822170000:270).

**`tables`** (seating tables on the floor plan)

| Column | Type | Null / default | Migration |
|---|---|---|---|
| `id` | uuid PK | default `gen_random_uuid()` | 20240101000000:34 |
| `event_id` | uuid FK `events` cascade | not null | :35 |
| `name` | text | not null | :36 |
| `capacity` | integer | default 8 | :37 |
| `shape` | `table_shape` | default `'circle'` | :38 |
| `position_x`, `position_y`, `rotation` | float | default 0 | :39-41 |
| `created_at`, `updated_at` | timestamptz | default `now()` | :42-43 |
| `description` | text | null | 20241121020000:2-3 |
| `width`, `height` | float | not null default 120 (backfill 180x100 for rectangle/oval) | 20251213020000:4-18 |
| `is_custom` | boolean | default false | 20260130020000:2-3 |

Index `tables_event_id_idx` (20260822170000:283).

**`guests`**

| Column | Type | Null / default | Migration |
|---|---|---|---|
| `id` | uuid PK | default `gen_random_uuid()` | 20240101000000:48 |
| `event_id` | uuid FK `events` cascade | not null | :49 |
| `table_id` | uuid FK `tables` on delete set null | null = unseated | :50 |
| `name` | text | not null (single full-name field) | :51 |
| `group_name` | text | null (legacy text, still written alongside `group_id`) | :52 |
| `email`, `notes` | text | null | :53-54 |
| `created_at`, `updated_at` | timestamptz | default `now()` | :55-56 |
| `dietary_preference` | text | null (backfilled from `notes`) | 20241121020000:6-13 |
| `group_id` | uuid FK `guest_groups` on delete set null | null | 20260126000000:87-97 |
| `party_size` | integer | not null default 1, `check (party_size >= 1)` | 20260619140100:13,26-27 |
| `partner_id` | uuid FK `guests` on delete set null | null, `check (partner_id is null or partner_id <> id)` | 20260619140100:14,30-31 |
| `tags` | text[] | not null default `'{}'` | 20260619140100:15 |

Indexes: `idx_guests_group_id`, `guests_tags_idx` (GIN), `guests_partner_id_idx`, `guests_event_id_idx`, `guests_table_id_idx`.

**`guest_groups`**: `id` uuid PK; `event_id` uuid FK cascade not null; `name` text not null; `color` text; `description` text; `created_at`/`updated_at` default now; `unique(event_id, name)` (20260126000000:2-11). `is_shared` boolean not null default false and `user_id` uuid not null FK `auth.users` cascade (20260126020000:10,25,35), `user_id` default `auth.uid()` (20260129000000:4-5). Has `updated_at` trigger.

**`shapes`** (decor: dance floor, stage, bar): `id`; `event_id` FK cascade not null; `name` text not null; `type` `shape_type` not null default `'circle'`, changed to `'square'` (20260102000000:4-5); `position_x`/`position_y` float default 0; `width`/`height` float not null default 120; `rotation` float default 0; `description` text; `created_at`/`updated_at` (20251213000000:12-25). `REPLICA IDENTITY FULL` (20260526000000:30).

**`floorplan_rooms`**: `id`; `event_id` FK cascade not null; `name` text not null default `'Main Room'`; `width_ft` float not null default 50; `height_ft` float not null default 80; `position_x`/`position_y` float not null default 0; `color` text (default `'#E5E7EB'` originally; default dropped and all values nulled by 20260807120000:8-10, column kept); `sort_order` int not null default 0; `created_at`/`updated_at` (20260131000000:2-14). Has `updated_at` trigger.

**`floorplan_templates`** (per-user reusable layouts): `id`; `user_id` uuid FK `public.users` cascade not null; `name` text not null; `room_width_ft`/`room_height_ft` float (legacy); `tables_json` jsonb not null default `'[]'`; `created_at`/`updated_at` (20260130000000:7-16). `rooms_json` jsonb default `'[]'` (20260131000000:126-127). `shapes_json` jsonb not null default `'[]'` (20260904120000:4-5). JSON element shapes are defined in `app/composables/useFloorplanTemplates.ts:13-44`: table `{name, shape, capacity, width, height, position_x, position_y, rotation, description?, is_custom?}`, room `{name, width_ft, height_ft, position_x, position_y, sort_order}`, shape `{name, type, width, height, position_x, position_y, rotation, description?}`.

#### 3.1.2 Sharing

**`event_shares`** (granted access): `id`; `event_id` FK cascade not null; `email` text; `role` `share_role` default `'viewer'`; `invite_token` text unique default `encode(gen_random_bytes(16), 'hex')`; `created_at` (20240101000000:60-67). Unique index `event_shares_event_lower_email_uq (event_id, lower(email)) where email is not null` (20260822100000:389-391; duplicates collapsed first, editor wins). Index `event_shares_email_event_idx (lower(email), event_id)`.

**`event_invitations`**

| Column | Type | Null / default | Migration |
|---|---|---|---|
| `id` | uuid PK | default | 20250101000000:2 |
| `event_id` | uuid FK `events` cascade | not null | :3 |
| `inviter_id` | uuid FK `users` (now on delete cascade) | not null | :4; 20251208010000 |
| `invitee_name`, `invitee_email` | text | not null | :5-6 |
| `token` | text unique | not null | :7 |
| `status` | text | not null default `'pending'`, `check (status in ('pending','accepted','revoked'))` | :8 |
| `created_at` | timestamptz | not null default now | :9 |
| `accepted_at` | timestamptz | null | :10 |
| `role` | `share_role` | default `'viewer'` | 20260128000000:5-6 |
| `resend_email_id` | text | null | 20260621120000:209 |
| `email_status` | text | not null default `'pending'` (`pending|sent|delivered|delayed|bounced|complained|failed`, comment :218-219, no CHECK) | :210 |
| `email_last_error` | text | null | :211 |
| `email_send_attempts` | integer | not null default 0 | :212 |
| `email_last_sent_at` | timestamptz | null | :213 |

Unique partial index `event_invitations_pending_email_uq (event_id, lower(invitee_email)) where status = 'pending'` (20260822100000:407-409; older duplicate pendings set to `revoked`).

#### 3.1.3 Billing

**`subscriptions`** (one row per user): `id`; `user_id` uuid not null unique FK `auth.users` cascade; `stripe_subscription_id` text unique; `stripe_price_id` text; `plan` `billing_plan` not null default `'free'`; `status` `stripe_subscription_status` not null default `'active'`; `current_period_start`/`current_period_end`; `cancel_at_period_end` boolean default false; `canceled_at`; `trial_end`; `created_at`/`updated_at` (20251229000000:60-74). `pending_plan` `subscription_tier` and `pending_plan_period_end` (20251230110000). `stripe_created_at`, `first_paid_invoice_id/at`, `second_paid_invoice_id/at`, `last_paid_invoice_id/at` (20260606092400:5-12). **Types only, no migration:** `provider` string (non-null), `apple_original_transaction_id`, `apple_product_id`, `apple_environment`. Grep for those four names finds only the types file (and `apple_transaction_id` in the passes migration), so web code never reads them.

**`stripe_customers`**: `id`; `user_id` not null unique FK `auth.users` cascade; `stripe_customer_id` text not null unique; `email`; `created_at` (20251229000000:10-16).

**`stripe_events`** (webhook idempotency journal): `id`; `stripe_event_id` text not null unique; `type` text not null; `created` timestamptz; `processed_at` timestamptz default now; `payload` jsonb not null (20251229000000:94-101). Added by 20260822100000:611-615, **missing from types**: `processing_started_at` timestamptz, `attempt_count` integer not null default 1, `last_error` text.

**`event_passes`**

| Column | Type | Null / default | Migration |
|---|---|---|---|
| `id` | uuid PK | default | 20260703090000:16 |
| `event_id` | uuid UNIQUE FK `events` cascade | originally not null; **nullable since** 20260704140000:18-19 (unattached pass) | :17 |
| `user_id` | uuid FK `auth.users` cascade | not null | :18 |
| `tier` | `event_pass_tier` | not null | :19 |
| `guest_cap` | integer | not null, `check (guest_cap > 0)` | :20 |
| `amount_paid_cents` | integer | not null default 0, `>= 0` | :22 |
| `currency` | text | not null default `'usd'` | :23 |
| `provider` | text | not null default `'stripe'`, `check (provider in ('stripe','apple'))` | :24 |
| `stripe_payment_intent_id` | text | null | :25 |
| `stripe_checkout_session_id` | text unique | null | :26 |
| `apple_transaction_id` | text unique | null | :27 |
| `purchased_at` | timestamptz | not null default now | :28 |
| `refunded_at` | timestamptz | null (only a refund revokes a pass) | :29 |
| `created_at`, `updated_at` | timestamptz | not null default now; update trigger | :30-31 |
| `ai_imports_used` | integer | not null default 0, `>= 0` | 20260704110000:13-14 |

Indexes: `event_passes_user_id_idx`; partial `event_passes_unattached_idx (user_id, purchased_at) where event_id is null and refunded_at is null`.

**`event_pass_payments`** (migration only, not in types; 20260822100000:624-640): `id`; `pass_id` FK `event_passes` cascade not null; `user_id` FK `auth.users` cascade not null; `stripe_payment_intent_id` text not null unique; `stripe_checkout_session_id` text unique; `target_tier` `event_pass_tier` not null; `amount_paid_cents` int not null `>= 0`; `currency` text not null default `'usd'`; `is_base` boolean not null default false; `refunded_at`; `voided_at`; `created_at`/`updated_at`. Ledger of every charge behind a pass so partial refunds can roll a pass back a tier. Backfilled from existing passes with `is_base = true` (:652-679).

**`event_pass_checkout_reservations`** (migration only; 20260822100000:681-688): `target_key` text PK (`'pass:<uuid>'` or `'event:<uuid>'`); `user_id` FK `auth.users` not null; `target_tier` not null; `expires_at` not null (35 minutes, :773); `created_at`/`updated_at`. Prevents two concurrent Stripe checkouts for the same target.

**`apple_notification_log`** (**types only**, types:63-89): `notification_uuid` string (required on insert), `notification_type`, `subtype`, `original_transaction_id`, `payload` Json, `created_at`. No migration, no edge function in `supabase/functions/` and no web code references it. Presumably the App Store Server Notifications journal for the iOS IAP backend, which lives outside this repo.

#### 3.1.4 Onboarding, analytics, activity

| Table | Columns | Migration | Purpose |
|---|---|---|---|
| `user_onboarding` | `user_id` uuid PK FK `auth.users` cascade; `tour_completed_at`, `tour_skipped_at` timestamptz null; `created_at`, `updated_at` not null default now | 20260704130000:9-15 | Account-scoped "seen the sample tour" state |
| `onboarding_status` | `user_id` uuid PK FK `auth.users` (cascade since 20251208000000); `free_sent`, `essentials_sent`, `signature_sent`, `elite_sent` boolean default false; `created_at`, `updated_at`; `core_sent` boolean default false (20260530000000:14-15) | 20251207000000 | One-time onboarding/welcome email flags per tier |
| `guest_lookup_activity` (not in types) | `id`; `event_id` FK cascade not null; `guest_id` uuid FK `guests` cascade null; `missed_key` text; `missed_query` text; `lookups` integer not null default 1; `first_at`, `last_at` timestamptz not null default now; `check ((guest_id is not null) <> (missed_key is not null))`; unique partial indexes on `(event_id, guest_id)` and `(event_id, missed_key)` | 20261123120000:22-46 | Public QR page activity: one row per guest who found their seat, one row per distinct unmatched search. No IP/device stored |
| `floorplan_import_attempts` (not in types) | `id`; `user_id` FK `auth.users` cascade not null; `event_id` FK `events` set null; `outcome` text not null `check in ('ok','no_entitlement','pass_cap','rate_limited','bad_file','too_large','extraction_failed')`; `media_type` text; `bytes` int; `tables`, `fixtures`, `seats` int; `confidence` real; `scale_source`, `source_kind`, `model` text; `cached` boolean; `duration_ms` int; `error` text; `created_at` | 20260902120000:13-36 | One row per AI floor-plan import attempt from the **web** endpoint |
| `conversion_log` | `id`; `fired_at` not null default now; `user_id` FK `auth.users` set null; `event_name`, `transaction_id` text not null; `has_gclid`, `has_gbraid`, `has_wbraid`, `has_ga_client_id` boolean not null default false; `sent` boolean not null; `http_status` int; `reason` text; `validation_messages`, `metadata` jsonb | 20260524000000:15-34 | Server-side ad conversion audit |

#### 3.1.5 Guest import learning (web import wizard)

| Table | Columns | Migration |
|---|---|---|
| `import_uploads` | `id`; `user_id` FK `auth.users` cascade not null; `created_at`; `event_id` FK `events` set null; `file_type` text not null `check in ('csv','xlsx')`; `file_signature`, `soft_signature`, `headers_set_hash` text not null; `column_count` int not null; `header_list` jsonb not null; `column_stats` jsonb; `chosen_mapping` jsonb; `confidence` numeric; `was_user_modified` boolean not null default false; `share_anonymous_structure` boolean not null default true. Added 20260117000000: `column_rating` jsonb, `column_rating_confidence` numeric, `user_chosen_columns` jsonb, `extraction_model` text, `rating_model` text, `required_user_column_selection` boolean not null default false | 20260116000000:10-40 |
| `import_signature_mappings` | `id`; `user_id` uuid null (null = global) FK `auth.users` cascade; `file_signature`, `soft_signature`, `headers_set_hash` text not null; `column_count` int not null; `mapping` jsonb not null; `updated_at`; `times_used` int not null default 1; `last_used_at`; `unique(user_id, file_signature)`; `header_set` jsonb not null default `'[]'` (20260116000100) | 20260116000000:54-72 |
| `import_header_popularity` | `header_normalized` text PK; `times_seen` and `times_chosen_as_{name,first,last,household,email,phone,notes}` int not null default 0; `updated_at`. Added 20260117010000: `times_selected`, `times_selected_green`, `times_selected_by_user`, `times_deselected_by_user`, `times_selected_as_nameish`, `times_seen_with_description` int default 0; `avg_score`, `last_score` numeric default 0; `last_description_normalized` text | 20260116000000:86-100 |
| `import_commits` | `id` uuid PK (client idempotency key); `user_id` not null; `event_id` FK cascade not null; `created_at`; `status` text not null default `'started'` `check in ('started','completed','failed')`; `dedupe_mode` text not null default `'none'` `check in ('none','exact_full_name','full_name_plus_party')`; `inserted_count`, `skipped_count` int not null default 0 | 20260116000000:103-115 |
| `import_metrics` | `id`; `user_id`; `created_at`; `event_id` set null; `file_type` text; `column_count` int; `mapping_match_type` text; `confidence` numeric; `was_user_modified`, `used_ai_arbitration`, `used_strong_cleaning`, `completed` boolean not null default false; `duration_ms` int | 20260116000000:123-141 |
| `import_user_header_prefs` | PK `(user_id, header_normalized)`; `preferred_selected` boolean not null; `updated_at` | 20260117010100:4-10 |
| `import_column_learning` | PK `(header_normalized, description_normalized)`; `times_seen`, `times_selected`, `times_selected_green` int default 0; `semantic_label_counts`, `semantic_label_avg_confidence`, `user_override_counts`, `extraction_success_counts` jsonb not null default `'{}'`; `updated_at` | 20260117020000:3-15 |

`import_signature_mappings` and `import_header_popularity` have no `.from()` call site in the snapshot (popularity is written via RPC from `server/import/learning.ts:149`).

#### 3.1.6 Rate limits and email

| Table | Columns | Migration | Purpose |
|---|---|---|---|
| `ai_import_rate_limits` | PK `(user_id, window_start)`; `count` int not null default 0; `updated_at` | 20251212000000:5-11 | Per-user hourly AI import counter (DB fallback when KV absent) |
| `auth_rate_limits` | `id`; `key` text not null; `window_start` not null; `count` int not null default 1; `created_at`, `updated_at`; `unique(key, window_start)` | 20260127000000:6-14 | Auth endpoint limiter fallback |
| `email_rate_limits` | `bucket` text PK; `count` int not null default 0; `window_started_at` not null default now | 20260621120000:100-104 | Fixed-window buckets for edge functions |
| `email_events` | `id`; `email_id` text not null; `event_type` text not null; `from_address`; `to_address` not null; `subject`; `bounce_type`, `bounce_subtype`, `bounce_message`; `raw_payload` jsonb; `event_timestamp` not null; `created_at` | 20260128100000:4-29 | Resend webhook log for the **Nuxt** email system |
| `email_delivery` | `id`; `resend_email_id`; `svix_event_id` unique; `template_key`; `recipient_email` not null; `related_type`, `related_id`; `status` not null default `'pending'`; `event_type`; `bounce_type`, `bounce_subtype`; `raw_payload` jsonb; `provider_created_at`; `created_at`, `updated_at` | 20260621120000:29-63 | Delivery ledger for the **edge-function/iOS** email system |
| `email_suppressions` | `email` text PK (lowercased); `reason` text not null (`bounce`/`complaint`); `created_at` | 20260621120000:169-173 | Do-not-send list |

#### 3.1.7 MCP / ChatGPT app

All created by `20260602232534_mcp_marketing_tools.sql`; service-role only.

| Table | Columns |
|---|---|
| `mcp_api_keys` | `id`; `user_id` FK `users` cascade not null; `label` text not null; `token_hash` text not null unique; `token_prefix` text not null; `expires_at`, `last_used_at`, `revoked_at`; `created_at`; `created_by` FK `users` set null; non-blank checks |
| `mcp_tool_access` | `id`; `user_id` not null; `tool_name` text not null; `enabled` boolean not null default true; `granted_by`; `granted_at`, `updated_at`; `unique(user_id, tool_name)` |
| `mcp_access_invites` | `id`; `email` not null; `tool_names` text[] not null default `'{}'` (must be non-empty); `invited_by`, `accepted_by`; `accepted_at`, `expires_at`, `revoked_at`; `created_at`. No code reference in the snapshot |
| `mcp_tool_audit_log` | `id`; `user_id` set null; `api_key_id` FK `mcp_api_keys` set null; `tool_name` not null; `success` boolean not null; `error_code`; `metadata` jsonb not null default `'{}'`; `created_at` |
| `mcp_tool_change_events` | `id`; `change_type` `mcp_tool_change_type` not null; `tool_name` not null; `actor_user_id`, `affected_user_id`; `summary` not null; `before_state`, `after_state` jsonb; `created_at` |

#### 3.1.8 Partner / referral program (types only, no migration, no code)

| Table | Columns (from types) |
|---|---|
| `partners` (types:1574) | `id`, `name`, `slug`, `commission_rules` Json (required), `retainer_amount`, `auto_payout`, `is_active`, `stripe_connect_account_id`, `stripe_onboarding_complete`, `created_at` |
| `partner_users` (types:1542) | `id`, `partner_id` FK partners, `user_id`, `role`, `created_at` |
| `partner_invitations` (types:1501) | `id`, `partner_id`, `invitee_email`, `token`, `role`, `status`, `accepted_at`, `created_at` |
| `partner_acquisitions` (types:1429) | `id`, `partner_id`, `payout_id` FK bounty_payouts, `customer_email`, `stripe_customer_id`, `stripe_subscription_id`, `plan`, `is_annual`, `amount_paid`, `bounty_amount`, `bounty_status`, `status`, `signup_date`, `second_payment_date`, `sixty_day_date`, `created_at` |
| `bounty_payouts` (types:117) | `id`, `partner_id`, `period_start`, `period_end`, `total_bounties`, `retainer_amount`, `net_payout`, `status`, `payout_date`, `stripe_transfer_id`, `created_at` |
| `referrals` (types:1613) | `id`, `referrer_id` FK users, `referee_id` FK users, `referee_email`, `referral_code`, `status`, `invite_sent_at`, `signed_up_at`, `converted_at`, `first_paid_at`, `reward_eligible_at`, `rewarded_at`, `referrer_reward_applied`, `created_at` |

Grep of `app server shared supabase/functions scripts` finds no `.from()` for any of these six tables. Other hits for "partners" in code refer to couples in the guest list, not this table.

### 3.2 Enums

| Enum | Values | Source |
|---|---|---|
| `subscription_tier` | `free`, `basic`, `pro`, `elite`, `core` | 20240101000000:2 (`free,basic,pro`); `elite` 20251206000000 / 20251230100000; `core` 20260530000000:8 |
| `billing_plan` | `free`, `basic`, `pro`, `elite`, `core` | 20251229000000:56; `core` 20260530000000:11 |
| `subscription_status` | `active`, `past_due`, `canceled`, `trialing` | 20240101000000:3 |
| `stripe_subscription_status` | `active`, `trialing`, `past_due`, `canceled`, `incomplete`, `incomplete_expired`, `unpaid`, `paused` | 20251229000000:39-48 |
| `event_pass_tier` | `starter`, `standard`, `premium` | 20260703090000:13 |
| `share_role` | `viewer`, `editor` | 20240101000000:5 |
| `table_shape` | `circle`, `rectangle`, `square`, `oval` | 20240101000000:4 |
| `shape_type` | `circle`, `rectangle`, `square`, `oval` | 20251213000000:8 |
| `mcp_tool_change_type` | `tool_added`, `tool_updated`, `tool_disabled`, `tool_enabled`, `tool_removed`, `access_granted`, `access_revoked` | 20260602232534:1-9 |

Text columns with CHECK-enumerated values: `event_invitations.status` (`pending|accepted|revoked`), `event_passes.provider` (`stripe|apple`), `import_uploads.file_type` (`csv|xlsx`), `import_commits.status` and `.dedupe_mode`, `floorplan_import_attempts.outcome`. Marketing names differ from enum values: edge code maps tiers to `free|core|essentials|signature|elite` (`supabase/functions/_shared/billing.ts:6`), i.e. DB `basic` = Essentials, `pro` = Signature.

### 3.3 RPCs and SQL functions

"SD" = SECURITY DEFINER. Grants are the net result after the hardening migrations (20260502, 20260523120000, 20260523130000, 20260712120000, 20260822170000).

**Callable by anon (public QR page)**

| Function | Args → returns | Behaviour | Migration |
|---|---|---|---|
| `get_event_by_qr_token` | `(p_token text)` → `table(id uuid, name text)` | SD, stable. Requires `p_token ~ '^[0-9a-f]{24}$'`. Granted `anon, authenticated, service_role` | 20260102010000; rewritten 20260822170000:191-207 |
| `search_guests_by_qr_token` | `(p_token text, p_query text, p_limit int default 8)` → `table(id, name, group_name, table_name, table_description)` | SD, stable. Query trimmed to 100 chars, min length 2, `limit least(greatest(coalesce(p_limit, 8), 1), 20)`. Since 20261126100000 matches on folded text: whole query contained, or every word present in any order with at least one word of 2+ chars | 20260102010000; 20260822170000:209-266; 20261126100000:85-158 |

**Callable by authenticated (direct clients such as iOS)**

| Function | Args → returns | Behaviour | Migration |
|---|---|---|---|
| `is_event_owner` | `(_event_id uuid)` → boolean | SD. `owner_id = auth.uid()`. Used inside RLS on `event_shares` | 20251202010000; 20251202030000:14-29 |
| `get_user_plan` | `(p_user_id uuid)` → text | SD, stable. Self or service_role JWT only; returns `users.subscription_tier` or `'free'` | 20251229000000; 20260502; 20260822170000:26-53 |
| `has_active_subscription` | `(p_user_id uuid)` → boolean | SD. Self or service_role; any `subscriptions` row with status `active`/`trialing` (note: includes plan `free`) | same; 20260822170000:55-81 |
| `event_has_active_pass` | `(p_event_id uuid)` → boolean | SD. True iff a non-refunded pass is attached and caller is owner, collaborator, or service_role. Passes never expire (20260704110000) | 20260703090000; 20260704090000; 20260704110000; 20260822170000:86-122 |
| `event_seating_summary` | `(p_event_ids uuid[])` → `table(event_id, total_guests, seated_guests, unseated_guests, total_capacity, open_seats)` | SD. Only events caller owns or is shared on | 20260619140000:17-77 |
| `event_collaborators` | `(p_event_id uuid)` → `table(email, full_name, role, is_owner)` | SD. Owner row first (`role='owner'`), then shares | 20260619140300:13-64 |
| `resolve_collaborator_names` | `(p_emails text[])` → `table(email, full_name)` | SD. Max 100 inputs; only people on a roster the caller can access (service_role unrestricted) | 20260502:51-67; 20260822170000:128-186 |
| `list_my_pending_invites` | `()` → `table(id, token, event_id, event_name, event_date, event_description, inviter_name, invitee_name, role, created_at)` | SD. Pending invites where `lower(invitee_email) = lower(auth.email())` | 20260619140200:22-61 |
| `accept_event_invitation` | `(p_token text)` → uuid (event id) | SD. Row-locks the invite; email must match; idempotent if already a collaborator; otherwise enforces `event_collaborator_limit`, inserts `event_shares`, marks accepted. Raises `COLLABORATION_NOT_INCLUDED` / `COLLABORATOR_LIMIT_REACHED` | 20260619140200:64-118; rewritten 20260822100000:528-605 |
| `create_event_invitation_enforced` | `(p_event_id uuid, p_invitee_name text, p_invitee_email text, p_token text, p_role share_role default 'viewer')` → uuid | SD. Owner only; rejects self-invite, existing collaborator, duplicate pending; enforces limit counting shares + pending invites | 20260822100000:420-499 |
| `revoke_event_invitation_enforced` | `(p_token text)` → boolean | SD. Sets `status='revoked'` where `inviter_id = auth.uid()` and pending | 20260822100000:501-525 |
| `invitation_delivery_status` | `(p_event_id uuid)` → `table(id, invitee_email, email_status, email_send_attempts, email_last_sent_at)` | SD. Owner only, pending invites only | 20260621120000:225-247 |
| `swap_event_pass` | `(p_event_id uuid, p_pass_id uuid)` → boolean | SD. Caller owns event; pass is caller's, unattached, unrefunded; refuses if `v_cap < v_guests`; detaches current pass and attaches chosen one in one transaction. Granted `authenticated` only | 20260806120000:8-65 |

**Service-role only**

| Function | Args → returns | Behaviour | Migration |
|---|---|---|---|
| `increment_pass_ai_imports` | `(p_event_id uuid)` → integer | SD. `ai_imports_used + 1` on the non-refunded pass; null if none | 20260704110000:39-55; anon revoked 20260712120000 |
| `event_collaborator_limit` | `(p_event_id uuid)` → integer | SD. See 3.4 | 20260822100000:345-373 |
| `mcp_create_event` | `(p_owner_id, p_name, p_description, p_date, p_location)` → `table(event_id, event_name, pass_id, pass_tier, pass_guest_cap)` | SD, checks `auth.role() = 'service_role'`. Per-account advisory lock; enforces event counts (3.4) | 20260822100000:5-134 |
| `mcp_import_guest_names` | `(p_event_id, p_names text[], p_guest_cap int)` → `table(id, name)` | SD. Inserts at most `p_guest_cap - current` names under an event lock | :137-178 |
| `mcp_event_guest_counts` | `(p_event_ids uuid[])` → `table(event_id, guest_count bigint)` | SD | :180-194 |
| `mcp_apply_seating_assignments` | `(p_event_id, p_assignments jsonb)` → integer | SD. Validates duplicates, guest/table membership, capacity (`TABLE_CAPACITY_EXCEEDED`), then updates `guests.table_id` | :197-286 |
| `mcp_update_event_table` | `(p_event_id, p_table_id, p_name default null, p_capacity default null)` → `table(id, name, capacity, assigned_guests)` | SD. `TABLE_CAPACITY_BELOW_OCCUPANCY`, `DUPLICATE_TABLE_NAME` | :288-340 |
| `reserve_event_pass_checkout` | `(p_pass_id, p_event_id, p_user_id, p_target_tier)` → text | SD. 35-minute reservation; `PASS_UPGRADE_REQUIRED`, `PASS_CHECKOUT_IN_PROGRESS` | :695-786 |
| `release_event_pass_checkout` | `(p_pass_id, p_event_id, p_user_id)` → boolean | SD | :788-820 |
| `record_event_pass_checkout` | 9 args → `table(pass_id, recorded)` | SD. Idempotent on payment intent/session; creates, upgrades in place, or re-purchases a refunded pass; writes `event_pass_payments` | :822-972 |
| `refund_event_pass_payment` | `(p_payment_intent_id, p_refunded_at default now())` → `table(user_id, pass_id, pass_refunded, resulting_tier)` | SD. Base refund voids upgrades and refunds the pass; upgrade refund rolls tier back with `guest_cap = case v_tier when 'starter' then 50 when 'standard' then 150 else 500 end` (:1046) | :975-1059 |
| `record_guest_lookup` | `(p_token text, p_guest_id uuid, p_query text)` → void | SD. Upserts `guest_lookup_activity`; misses need 3+ chars, are skipped if the name is on the list, and stop at 200 distinct misses per event | 20261123120000:74-148 |
| `consume_rate_limit` | `(p_bucket, p_max, p_window_seconds)` → `table(allowed, retry_after_seconds)` | SD. Fixed window on `email_rate_limits` | 20260621120000:114-164 |
| `is_email_suppressed` | `(p_email)` → boolean | SD. Suppression row, or permanent bounce/complaint in `email_delivery` within 90 days | :183-203 |
| `purge_email_delivery_payloads` | `()` → void | SD. Null payloads after 30 days, delete rows after 180 | :80-95 |
| `consume_auth_rate_limit` | `(p_key, p_window_start, p_max_attempts)` → integer | SD | 20260127000000:29-57 |
| `cleanup_auth_rate_limits` | `(p_older_than_hours int default 24)` → integer | SD | :61-82 |
| `consume_ai_import_rate_limit` | `(p_window_start timestamptz)` → integer | SD. Body requires `auth.uid()` (raises `unauthenticated`), but EXECUTE was revoked from `authenticated` at 20260523120000:73. As written in the repo this is unreachable for a user JWT and raises for a service-role call; call site `server/utils/aiImportRateLimit.ts:112` | 20251212000000:38-67 |
| `increment_import_header_popularity`, `increment_import_column_learning` | `(batch jsonb)` → void | SD. Aggregate learning counters; the latter was broken for existing rows until 20260808200000 | 20260116000200; 20260117010000; 20260117020000; 20260808200000 |
| `create_default_guest_groups` | `(p_event_id uuid)` → void | SD. Inserts the six default groups | 20260126000002; 20260130010000 |
| `is_email_bounced`, `get_email_stats` | `(check_email text)` → boolean; `(days_back int default 30)` → `table(event_type, count)` | SD, Nuxt email system | 20260128100000:57-84 |

**Not directly callable (trigger or internal):** `handle_new_user`, `sync_subscription_to_users`, `create_default_groups_on_event_insert`, `enforce_sample_event_rules`, `enforce_sample_guest_cap`, `enforce_event_creation_entitlement`, `fn_posthog_event_created` (all SD, EXECUTE revoked from every API role, 20260822170000:14-21); `update_guest_groups_updated_at`, `handle_updated_at` (not SD); `enforce_show_tablemates_owner_only` (SECURITY INVOKER, 20261125120000:16); `guest_search_fold(text)` (immutable, not SD, revoked from public/anon/authenticated, 20261126100000:37-83); `prevent_referred_by_change()` (referenced only, never created in repo).

**Types vs migrations for functions.** The types list 30 functions (types:2073-2194). Present in migrations but missing from types: `swap_event_pass`, `create_event_invitation_enforced`, `revoke_event_invitation_enforced`, `event_collaborator_limit`, the five `mcp_*`, the four `*_event_pass_checkout` / `refund_event_pass_payment`, `record_guest_lookup`, `guest_search_fold`.

**RPCs the web code never calls** (grep of `.rpc(`): `event_seating_summary`, `event_collaborators`, `list_my_pending_invites`, `invitation_delivery_status`, `swap_event_pass`, `event_has_active_pass`, `get_user_plan`, `has_active_subscription`. Their migrations say they exist for the native client (for example 20260619140200:1-2, 20260806120000:1-7). The web does the equivalent through service-role Nitro endpoints.

### 3.4 Triggers

| Trigger | On | Timing | Function | Effect |
|---|---|---|---|---|
| `on_auth_user_created` | `auth.users` | AFTER INSERT | `handle_new_user` | Inserts `public.users (id, full_name)`; `legacy_free` therefore defaults to false for new signups (20240101000000:115-126) |
| `on_subscription_change` | `subscriptions` | AFTER INSERT OR UPDATE | `sync_subscription_to_users` | Sets `users.subscription_tier` to the plan when status is `active`/`trialing`, else `free`; maps the 8 Stripe statuses onto the 4 legacy ones (20251230000000:7-37) |
| `create_default_groups_trigger` | `events` | AFTER INSERT | `create_default_groups_on_event_insert` | Six groups per new event: `Family #ef4444`, `Family Friend #f97316`, `Friends #eab308`, `Guest #3b82f6`, `Other #8b5cf6`, `Wedding Party #ec4899` (20260130010000:17-25) |
| `events_sample_rules` | `events` | BEFORE INSERT OR UPDATE | `enforce_sample_event_rules` | See below |
| `events_creation_entitlement` | `events` | AFTER INSERT | `enforce_event_creation_entitlement` | See below |
| `trg_posthog_event_created` | `events` | AFTER INSERT | `fn_posthog_event_created` | If owner's `analytics_consent` is true, posts `sample_event_provisioned` or `real_event_created` to PostHog via `pg_net`; errors swallowed (20260810230735:21-58) |
| `trg_show_tablemates_owner_only` | `events` | BEFORE UPDATE OF `show_tablemates` | `enforce_show_tablemates_owner_only` | See below |
| `guests_sample_cap` | `guests` | BEFORE INSERT | `enforce_sample_guest_cap` | See below |
| `guest_groups_updated_at` | `guest_groups` | BEFORE UPDATE | `update_guest_groups_updated_at` | `updated_at = now()` |
| `on_floorplan_templates_updated`, `on_floorplan_rooms_updated`, `event_passes_updated_at`, `user_onboarding_updated_at` | respective tables | BEFORE UPDATE | `handle_updated_at` | `updated_at = now()` |

There is **no `updated_at` trigger on `events`, `tables`, `guests`, `shapes`, `users` or `subscriptions`** in the repo; those columns only carry the insert default unless the writer sets them. A trigger using `prevent_referred_by_change()` presumably exists on `users` out-of-band (20260523130000:67-73 says "trigger function on the users table").

**Entitlement and limit rules, quoted**

*Sample event rules* (20260704140000:28-70). On INSERT: `IF NEW.is_sample AND auth.uid() IS NOT NULL THEN RAISE EXCEPTION 'Sample events are created automatically and cannot be created manually'`. On UPDATE: `IF NEW.is_sample IS DISTINCT FROM OLD.is_sample THEN RAISE EXCEPTION 'is_sample cannot be changed'`; and for a sample edited by a user JWT, changing any of `name`, `description`, `date`, `location`, `slug`, `qr_code_token` raises "The sample event is a demo and cannot be customized". Room dimensions stay editable. One sample per owner is guaranteed by the unique partial index.

*Sample guest cap* (20260704140000:73-103): service role exempt; otherwise `IF v_count >= 30 THEN RAISE EXCEPTION 'The sample event is capped at 30 guests …'` (26 seeded guests plus room to play).

*Event creation paywall* (current body 20260806130000:12-71): exempt when `auth.uid() is null` (service role) or `new.is_sample`. Then in order:
1. `exists (select 1 from public.subscriptions where user_id = new.owner_id and plan is not null and plan::text <> 'free' and status::text in ('active', 'trialing'))` → allow, no pass touched.
2. Claim the oldest unattached, unrefunded pass (`order by purchased_at limit 1 for update skip locked`) by setting its `event_id` → allow.
3. `users.legacy_free = true` → allow.
4. Otherwise `raise exception 'EVENT_PASS_REQUIRED: An Event Pass is required to create your event'`.

The trigger checks that an entitlement exists, not how many events it covers. Per-plan event counts are enforced only in the API layer (`server/api/events.post.ts`) and in `mcp_create_event` (20260822100000:51-57, 114-116): `core` 1, `basic` 3, `pro` 10, `elite` 100, legacy free 1 ("EVENT_LIMIT_REACHED: Legacy accounts are limited to 1 event"), sample events excluded from the count.

*Collaborator limits* (function, not trigger; 20260822100000:345-370): `greatest(subscription_limit, pass_limit)` where the owner's active/trialing subscription gives `when 'pro' then 2 when 'elite' then 5 else 0` and a non-refunded pass on the event gives `when 'premium' then 2 else 0`. `create_event_invitation_enforced` counts distinct emails across `event_shares` plus pending invitations; `accept_event_invitation` counts `event_shares` rows. `v_limit <= 0` raises `COLLABORATION_NOT_INCLUDED`, `v_count >= v_limit` raises `COLLABORATOR_LIMIT_REACHED`.

*Pass claims and swaps*: claim in the creation trigger above; `swap_event_pass` refuses with "Pass covers up to % guests but the event has %" when `v_cap < v_guests`.

*AI import caps*: the DB stores only the counter (`event_passes.ai_imports_used`) and the atomic `increment_pass_ai_imports`. The cap numbers (20 for standard, 50 for premium, starter has no AI import) are in the migration comment (20260704110000:7,17) and enforced in code: `shared/billing/plans.ts:588-591`, `supabase/functions/_shared/billing.ts:103-106`, checked in `supabase/functions/ai-import-guests/index.ts:98-101` and `supabase/functions/ai-import-floorplan/index.ts`. Hourly attempt limits (10/25/50) use `consume_rate_limit` buckets.

*Guest caps on real events*: none in SQL. Pass caps 50/150/500 appear in SQL only inside `refund_event_pass_payment` (:1046) and as the stored `event_passes.guest_cap`; enforcement is `server/api/guests.post.ts:66-133`, the import endpoints, and `mcp_import_guest_names`.

*`show_tablemates` owner-only* (20261125120000:13-45): no-op when the value is unchanged; allows service role / postgres; allows `auth.uid() = old.owner_id`; otherwise `raise exception 'Only the event owner can change who guests see at their table.' using errcode = '42501'`.

### 3.5 RLS in brief

Shared-access policies match `event_shares.email = (select auth.jwt() ->> 'email')` (exact, case-sensitive) in most tables; `guest_groups` uses `auth.email()`; the SD RPCs use `lower()` on both sides.

| Table | Select | Insert | Update | Delete | Source |
|---|---|---|---|---|---|
| `users` | own row | none (trigger) | own row, column-agnostic | none | 20240101000000:77-78 |
| `events` | owner; any shared user | owner (`owner_id = auth.uid()`), then triggers | owner; shared editor | owner | 20241121013000:16-19; 20251202000000:9-29 |
| `tables`, `guests`, `shapes` | owner; any shared user | owner; shared editor | owner; shared editor | owner; shared editor | 20241121013000; 20251202000000:31-119; 20251213000000:32-94 |
| `floorplan_rooms` | owner; shared user | owner; editor | owner; editor | owner; editor | 20260131000000:23-103 |
| `guest_groups` | owner or any shared user of the event; or `is_shared = true and user_id = auth.uid()` | owner or editor | owner or editor | owner or editor | 20260126000001; 20260126020000:46-63 |
| `floorplan_templates` | `user_id = auth.uid()` | same | same | same | 20260130000000:25-38 |
| `event_shares` | owner via `is_event_owner(event_id)`; the share's own email | **no policy** (only SD RPC / service role) | owner | owner | 20251202000000:2-6; 20251202030000; 20260129010000 |
| `event_invitations` | inviter; invitee by JWT email | **policy dropped and INSERT privilege revoked** | **UPDATE privilege revoked** | inviter | 20250101000000:23-27; 20251201010000; 20251201020000; 20260822100000:414-418 |
| `event_passes` | `auth.uid() = user_id` (buyer only; collaborators cannot read the row, they must use `event_has_active_pass`) | none | none | none | 20260703090000:45-46 |
| `subscriptions`, `stripe_customers` | own row | none | none | none | 20251229000000:25-26, 85-86 |
| `user_onboarding` | own | own | own | none | 20260704130000:24-31 |
| `onboarding_status` | own; service role all | service role | service role | service role | 20251207000000:15-24 |
| `guest_lookup_activity` | owner; shared users | none (SD function only) | none | none | 20261123120000:52-72 |
| `import_uploads`, `import_commits`, `import_metrics`, `import_user_header_prefs` | own | own | own | own | 20260116000000:159-240; 20260117010100 |
| `import_signature_mappings` | own or global (`user_id is null`) | own | own | own | 20260116000000:181-196 |
| `import_header_popularity`, `import_column_learning` | `using (true)` | none | none | none | 20260116000000:200-202; 20260117020000:22-24 |
| `ai_import_rate_limits` | own (authenticated) | own | own | none | 20251212000000:16-36 |
| `auth_rate_limits`, `stripe_events` | restrictive "deny all to clients" | | | | 20260523120000:111-127 |
| `email_events` | service_role policies only | | | | 20260128100000:45-54 |
| `email_delivery`, `email_rate_limits`, `email_suppressions`, `conversion_log`, `mcp_*` (5), `floorplan_import_attempts`, `event_pass_payments`, `event_pass_checkout_reservations` | RLS on, no policies: service role only (the last two also `revoke all … from anon, authenticated`) | | | | respective migrations |

Anonymous access by token exists only through `get_event_by_qr_token` and `search_guests_by_qr_token`. The public map and lookup recording go through Nitro (`server/api/public/events/[token]/map.get.ts`, `lookup.post.ts`) with the service role.

Observation for direct clients: the `users` UPDATE policy is not column-restricted and no migration in the repo adds column grants or a guard trigger for `legacy_free`, `is_owner`, `subscription_tier` or `subscription_status`. Whether the live database guards these (as it apparently does for `referred_by`) cannot be determined from the snapshot.

### 3.6 Realtime publication (`supabase_realtime`)

| Table | Evidence |
|---|---|
| `floorplan_rooms` | `ALTER PUBLICATION supabase_realtime ADD TABLE public.floorplan_rooms` (20260317000000:2) |
| `shapes` | 20260526000000:20-26, plus `REPLICA IDENTITY FULL` |
| `events` | 20260526010000:14-20 |
| `tables`, `guests` | No migration adds them. 20260526000000:11-12 states they are "already in the default publication from earlier migrations" and 20260526010000:7-8 lists prod as having `floorplan_rooms, tables, guests, shapes`. Added out-of-band |
| `event_shares`, `users` | Subscribed to by the web (`app/composables/useCollaborationPermissions.ts:43-49`, `app/pages/auth/pending-verification.vue:180-186`) but no migration adds them. Publication membership unknown from the snapshot |

Web subscriptions: `app/composables/useEventRealtime.ts:190-218` opens one channel `event:${eventId}` with `postgres_changes` on `tables`, `shapes`, `guests`, `floorplan_rooms` (filter `event_id=eq.…`) and `events` (filter `id=eq.…`). Presence is Realtime Presence only (`app/composables/useEventPresence.ts:299`), not stored.

### 3.7 Storage buckets

None. No migration touches `storage.*`, and grep for `.storage`, `storage.from`, `createBucket` across `app server shared supabase scripts` returns nothing. PDFs and QR signs are generated per request; AI import files are processed in memory.

### 3.8 Recent schema changes (2026-08 onward)

There are 14 migrations with timestamp >= 20260801.

1. **`20260806120000_swap_event_pass_rpc.sql`**: adds `swap_event_pass(p_event_id, p_pass_id)` (SD, `authenticated` only). Written for native clients because `event_passes` RLS is select-only; mirrors the web's service-role swap in `server/api/events.post.ts`. Refuses to move an event below its guest count.
2. **`20260806130000_entitlement_before_pass_claim.sql`**: rewrites `enforce_event_creation_entitlement`. New order: paid active/trialing subscription (no pass spent), then oldest unattached pass, then `legacy_free`, else `EVENT_PASS_REQUIRED`. Previously the pass was claimed first even for subscribers.
3. **`20260807120000_remove_room_colors.sql`**: `alter table public.floorplan_rooms alter column color drop default` and `update … set color = null`. Column retained because deployed clients still select and insert it; to be dropped later.
4. **`20260808200000_fix_import_column_learning_rpc.sql`**: fixes `increment_import_column_learning` (`select key from jsonb_object_keys(...)` → `select jsonb_object_keys(...)`); every call for an already-seen header had been aborting. Grants restated as service-role only.
5. **`20260810230735_analytics_consent_gate.sql`** (applied directly to prod on 2026-08-10, committed after): `create extension if not exists pg_net`; adds `users.analytics_consent` boolean and `users.analytics_consent_at`; adds `fn_posthog_event_created` and trigger `trg_posthog_event_created` on `events` AFTER INSERT, firing only when consent is true.
6. **`20260822100000_mcp_atomic_entitlements.sql`** (1059 lines):
   - Five service-role MCP RPCs: `mcp_create_event`, `mcp_import_guest_names`, `mcp_event_guest_counts`, `mcp_apply_seating_assignments`, `mcp_update_event_table`.
   - `event_collaborator_limit` and DB-enforced collaboration: de-duplicates `event_shares` and pending `event_invitations`, adds the two unique indexes, **drops the invitation INSERT policies and revokes INSERT/UPDATE on `event_invitations` from `anon, authenticated`**, adds `create_event_invitation_enforced` and `revoke_event_invitation_enforced`, and rewrites `accept_event_invitation` to lock, lowercase, and enforce the cap (an already-accepted token used by a non-collaborator now raises "This invitation has already been used").
   - `stripe_events`: adds `processing_started_at`, `attempt_count` (not null default 1), `last_error`; backfills `processing_started_at`.
   - New tables `event_pass_payments` (backfilled) and `event_pass_checkout_reservations`.
   - New service-role RPCs `reserve_event_pass_checkout`, `release_event_pass_checkout`, `record_event_pass_checkout`, `refund_event_pass_payment`.
7. **`20260822151530_mcp_atomic_entitlements_indexes.sql`**: `event_pass_checkout_reservations_user_id_idx` (idempotent repeat).
8. **`20260822151821_mcp_webhook_compat_default.sql`**: `stripe_events.processed_at set default now()` (rolling-deploy safety).
9. **`20260822170000_security_and_query_hardening.sql`**: revokes EXECUTE on the four entitlement/analytics trigger functions from all roles; rewrites `get_user_plan` and `has_active_subscription` to require the matching user or a service-role JWT; `event_has_active_pass` now answers only for owner/collaborator/service role; `resolve_collaborator_names` limited to accessible rosters and 100 inputs; `get_event_by_qr_token` and `search_guests_by_qr_token` require the 24-hex token format, escape `%`, `_`, `\` in the query, cap the query at 100 chars and the limit at 20, and get explicit anon grants; adds 13 indexes (`events_owner_id_idx`, `event_shares_email_event_idx`, `event_invitations_invitee_pending_idx`, `event_invitations_inviter_id_idx`, `guests_event_id_idx`, `guests_table_id_idx`, `tables_event_id_idx`, six `mcp_*` FK indexes).
10. **`20260902120000_floorplan_import_attempts.sql`**: new service-only table `floorplan_import_attempts`. The header notes that `event_passes.ai_imports_used` "was never written by the web endpoint" before this work.
11. **`20260904120000_floorplan_template_shapes.sql`**: `floorplan_templates.shapes_json jsonb NOT NULL DEFAULT '[]'`. Before this, saving and reloading a template dropped shapes.
12. **`20261123120000_guest_lookup_activity.sql`**: `events.show_tablemates boolean not null default false`; table `guest_lookup_activity` with read-only RLS for owner and shared users; service-role RPC `record_guest_lookup`.
13. **`20261125120000_show_tablemates_owner_only.sql`**: trigger `trg_show_tablemates_owner_only` so an editor cannot flip the flag through the "Editors update events" policy.
14. **`20261126100000_guest_search_normalized_matching.sql`**: adds `guest_search_fold(text)` (lowercase, accent folding via `translate`, apostrophes removed, hyphen/dot/comma/dashes to spaces, whitespace collapsed) and rewrites only the matching predicate of `search_guests_by_qr_token`. Signature, grants, limits unchanged. The same fold map lives in `shared/guestQuery.ts`.

**2026-06 and 2026-07 (shorter list)**

- `20260602232534_mcp_marketing_tools.sql`: enum `mcp_tool_change_type`; tables `mcp_api_keys`, `mcp_tool_access`, `mcp_access_invites`, `mcp_tool_audit_log`, `mcp_tool_change_events`.
- `20260606092400_add_stripe_payout_audit_fields.sql`: seven invoice/lifecycle columns on `subscriptions`.
- `20260619140000_event_seating_summary.sql`: RPC `event_seating_summary`.
- `20260619140100_guest_party_partner_tags.sql`: `guests.party_size`, `partner_id`, `tags` plus checks and indexes.
- `20260619140200_event_invite_rpcs.sql`: `list_my_pending_invites`, `accept_event_invitation`.
- `20260619140300_event_collaborators_rpc.sql`: `event_collaborators`.
- `20260619140400_revoke_public_execute_on_new_rpcs.sql`: revoke PUBLIC on the four RPCs above.
- `20260621120000_ios_email_delivery_system.sql`: `email_delivery`, `email_rate_limits`, `email_suppressions`; `consume_rate_limit`, `is_email_suppressed`, `purge_email_delivery_payloads`, `invitation_delivery_status`; five delivery columns on `event_invitations`.
- `20260703090000_event_passes.sql`: enum `event_pass_tier`, table `event_passes`, `event_has_active_pass`.
- `20260704090000_event_pass_bounded_window.sql`: 90-day / 548-day window (superseded the same day).
- `20260704110000_pass_never_expires_ai_cap.sql`: passes never expire; `ai_imports_used`; `increment_pass_ai_imports`.
- `20260704120000_sample_events.sql`: `events.is_sample`, one-sample-per-owner index, `users.sample_event_provisioned_at`.
- `20260704130000_user_onboarding.sql`: table `user_onboarding`.
- `20260704140000_pass_first_purchase.sql`: `event_passes.event_id` nullable; the three enforcement triggers.
- `20260712120000_revoke_anon_execute_hardening.sql`: revoke anon EXECUTE on seven RPCs.
- `20260718170000_add_users_is_owner.sql`: `users.is_owner`.

### 3.9 Named items

Greps below cover the whole snapshot excluding `package-lock.json`.

| Item | Finding |
|---|---|
| **`seat_index`** | **No column anywhere.** `seat_index` (snake case) has zero hits. `seatIndex` exists only as a derived, in-memory field in the 3D viewer: `app/types/floorplan3d.ts:59-62` says "The current DB schema does not persist seat index; we derive this in the 3D adapter". Other hits: `app/composables/useFloorPlan3DAdapter.ts`, `useChairLayout.ts`, `useInstancedChairs.ts`, `useSelection.ts`, `useSearchIndex.ts`, `app/components/floorplan3d/*`. Seating is table-level only (`guests.table_id`) |
| **`assigned_seating`** | Does not exist (0 hits for `assigned_seating|assignedSeating`) |
| **`show_seat_numbers`** | Does not exist (0 hits for `show_seat_numbers|showSeatNumbers`) |
| **Grid config** | No grid or snap column or JSON in the database. Grid settings are browser `localStorage` per event: `app/components/events/EventWorkspace.vue:896-990`, shape `{showGrid, snapToGrid, gridSpacing, showRoomBoundary}`, defaults `false, false, 48, true`. Consumed by `app/components/floorplan/FloorplanCanvas.vue` and `FloorplanSettings.vue`. (`supabase/seed_floorplan_test_event.sql:5,14` describes a 40px grid at 10px = 1ft, as seed commentary only) |
| **QR templates / sign settings** | No columns or tables. The only QR-related columns are `events.qr_code_token` (20240101000000:27) and `events.slug`. Sign options (size, template, accent, fonts, text) are defined in `shared/qrSign.ts:17-91`, held in component state in `app/components/qr/QrSignModal.vue:48-70`, and sent per request to `server/api/events/[eventId]/qr-sign.pdf.post.ts` via `server/utils/qrSignData.ts`. Nothing is persisted |
| **`show_tablemates`** | `events.show_tablemates boolean not null default false` (20261123120000:16-17); owner-only trigger (20261125120000). Written directly from the client by the owner at `app/components/events/EventWorkspace.vue:1659-1669`; toggle UI in `app/components/qr/ShareEventModal.vue:211-230` (only passed down when `isOwner`, EventWorkspace:416); read with the service role in `server/api/public/events/[token]/map.get.ts:67-76`. Present in types (types:533) |
| **Guest lookup / scan activity** | Table `guest_lookup_activity` (20261123120000:22-46; not in types). Written only by `record_guest_lookup`, called from `server/api/public/events/[token]/lookup.post.ts:34`. Read through RLS by `server/api/events/[eventId]/scan-activity.get.ts:28-45`, summarised by `shared/scanActivity.ts`, displayed in `app/components/qr/ShareEventModal.vue`; test `tests/scanActivity.spec.ts`. No separate "scan" table; a page view without a lookup is not recorded |
| **Partner / plus-one / party** | `guests.party_size int not null default 1` (>= 1), `guests.partner_id uuid` self-FK (set null, not self), both 20260619140100. Web usage: `partner_id` is written when seeding (`supabase/functions/provision-sample-event/index.ts:219-227`, `server/api/events/[eventId]/import-sample.post.ts:141`) and read by auto-seat (`shared/autoSeat.ts:20,107,120`). `party_size` is only ever written as `1` (`provision-sample-event/index.ts:209`, demo mock `app/utils/demoDb.ts:141`); the web guest form does not edit either field (`app/components/guests/GuestForm.vue:358-365` payload is `name, group_id, group_name, notes, dietary_preference, table_id`). No `plus_one` column exists; couples are two guest rows linked both ways |
| **Tags** | `guests.tags text[] not null default '{}'` with GIN index (20260619140100:15,33). Web writes only empty arrays (`GuestForm.vue:380` demo path, `demoDb.ts:147`); no web UI reads or edits tags. The migration header says the column backs iOS guest-detail chips |
| **Children** | No column or table. Children are separate `guests` rows. The word appears only in import extraction code (`supabase/functions/ai-import-guests/lib/extract.ts:1`, `index.ts:4`, `server/import/*`) |
| **Dietary** | `guests.dietary_preference text` (20241121020000:6-7). Written by `GuestForm.vue:363`, `server/api/guests.post.ts:16,141`, import (`server/api/import/commit.post.ts`, `execute.post.ts`, `server/import/dietaryExtractor.ts`), MCP (`server/mcp/plannerActionQueries.ts`); read by `app/components/guests/GuestSidebar.vue`, exports (`server/utils/guestExportLogic.ts`, `guestExportPdf.ts`, `guests/export.xlsx.get.ts`), search (`app/composables/useSearchIndex.ts`) |
| **RSVP** | **No RSVP column, table or enum.** The only schema-like mention is the dead `shared/types/domain.ts:37` (`rsvp_status`). Other hits are import heuristics that ignore RSVP columns in uploaded sheets (`server/api/import/execute.post.ts:125`) and marketing/legal copy |
| **Referral / partner program** | `users.referral_code`, `users.referred_by`, tables `referrals`, `partners`, `partner_users`, `partner_invitations`, `partner_acquisitions`, `bounty_payouts` exist **only in the types file**; the only migration trace is `prevent_referred_by_change()` at 20260523130000:67-73. No code reads or writes any of them |
| **Attribution** | `users.gclid`, `gbraid`, `wbraid`, `ga_client_id`, `ga_session_id`, `utm_source`, `utm_medium`, `utm_campaign`, `utm_term`, `utm_content`, `landing_path`, `landing_referrer`, `attribution_captured_at`, `signup_conversion_fired_at` (20260523000000). Captured by `app/composables/useAttribution.ts`, written by `server/api/account/attribution.post.ts`, consumed by `server/utils/conversions.ts`, `server/utils/purchaseAttribution.ts`, `server/api/auth/verify.get.ts`, `server/api/stripe/webhook.post.ts`, `server/services/marketing/liveMetrics.ts`. Related: `conversion_log`; `users.analytics_consent(_at)` written from the client at `app/composables/useConsentMode.ts:134` and read at `server/utils/conversions.ts` |
| **ChatGPT / MCP usage** | No table or column named `chatgpt_*`, `mcp_usage`, `gpt_usage` or `usage_events`. MCP state is `mcp_api_keys` (`server/mcp/auth.ts`), `mcp_tool_access` (`server/mcp/access.ts`, `authorization.ts`), `mcp_tool_audit_log` (per-call log, `server/mcp/authorization.ts`), `mcp_tool_change_events` (`server/mcp/changeLog.ts`), `mcp_access_invites` (unused in code). The MCP planner writes through the `mcp_*` RPCs (`server/mcp/plannerActionQueries.ts:116,190,445,664,738,1001`; `plannerQueries.ts:168`) |
| **Event passes** | `event_passes` (3.1.3), `event_pass_payments`, `event_pass_checkout_reservations`, enum `event_pass_tier`, functions in 3.3, triggers in 3.4. Web call sites: `server/api/billing/purchase-pass.post.ts`, `passes.get.ts`, `entitlement.get.ts`, `server/api/events.post.ts`, `server/api/events/[eventId]/pass.get.ts`, `server/api/stripe/webhook.post.ts:415,546,770`, `server/utils/eventCreationGate.ts`, `importEntitlement.ts`, `server/mcp/eventEntitlement.ts`, `billingContext.ts`, `server/api/admin/pass-usage.get.ts`; edge functions `ai-import-guests`, `ai-import-floorplan`, `send-event-invitation`, `resend-event-invitation`. `apple_transaction_id` and `provider = 'apple'` exist in the schema but nothing in this repo writes them |
| **`is_sample` / sample events** | `events.is_sample boolean not null default false` + unique index (20260704120000); `users.sample_event_provisioned_at`; triggers `events_sample_rules`, `guests_sample_cap` (30). Created only by the service role: `supabase/functions/provision-sample-event/index.ts:119-238` (checks the marker, inserts event with `is_sample: true`, room, tables, guests, partner links, then sets the marker; handles unique violation `23505`). Read in `app/pages/events/index.vue`, `app/pages/events/[id]/manage.vue`, `app/pages/subscription.vue`, `app/components/events/EventForm.vue`, `EventWorkspace.vue`, `server/api/guests.post.ts:58,80`, `server/api/events.post.ts:75`, `server/api/billing/purchase-pass.post.ts`, `server/mcp/eventEntitlement.ts`, `server/api/events/[eventId]/import-sample.post.ts`; cleanup script `scripts/cleanup-nonbuyer-sample-events.sql` |
| **`legacy_free`** | `users.legacy_free boolean not null default false`, backfilled true (20260530010000). Read by the creation trigger (20260806130000:62-65), `mcp_create_event` (20260822100000:102-116), `server/api/events.post.ts:41-50`, `server/utils/eventCreationGate.ts`, `server/api/auth/session.get.ts`, `server/api/billing/me.get.ts`, `entitlement.get.ts`, `server/mcp/provisioning.ts`, `eventEntitlement.ts`, `plannerQueries.ts`, `app/composables/useSubscriptionGate.ts`. Never written by application code |
| **`is_owner`** | Two different things. (a) `users.is_owner boolean default false` (20260718170000), the app-owner admin flag, read only at `server/api/admin/pass-usage.get.ts:33-39`. (b) the `is_owner` output column of RPC `event_collaborators` (20260619140300:18). Unrelated to `is_event_owner()` |
| **`user_onboarding`** | Table (20260704130000). Columns `user_id`, `tour_completed_at`, `tour_skipped_at`, `created_at`, `updated_at`. Read and upserted directly from the client in `app/components/onboarding/SampleEventTour.vue:117-134` (`upsert … onConflict: 'user_id'`). Distinct from `onboarding_status` (email flags; `server/emails/onboardingController.ts`) |
| **`floorplan_import_attempts`** | Table (20260902120000; not in types). Inserted best-effort by `server/api/events/[eventId]/floorplan/ai-import.post.ts:65-72` with the service role. The edge function `supabase/functions/ai-import-floorplan/index.ts` (the native path) has no reference to this table, so native imports leave no row here |
| **Floorplan templates** | `floorplan_templates` with `tables_json`, `rooms_json`, `shapes_json`, legacy `room_width_ft`/`room_height_ft`. Sole data-access site: `app/composables/useFloorplanTemplates.ts:148-252` (select, update, insert, delete directly via RLS). UI in `app/components/floorplan/FloorplanSettings.vue` and `app/components/events/EventForm.vue` |
| **Rooms** | `floorplan_rooms` (20260131000000), in the realtime publication, `color` retired (20260807120000). Access: `app/composables/useFloorplanRooms.ts:60-211` (select, insert, update, delete, reorder via `sort_order`), `app/components/floorplan/FloorplanSettings.vue`, `EventWorkspace.vue`, `app/pages/events/new.vue`, `server/utils/floorplanExport.ts`, `server/mcp/floorplanPlacement.ts`, `server/api/public/events/[token]/map.get.ts`, `supabase/functions/provision-sample-event/index.ts:182`. Legacy `events.room_width_ft/room_height_ft` remain and are still referenced (`EventWorkspace.vue`, `useFloorplanTemplates.ts`, `server/mcp/floorplanPlacement.ts`, sample provisioning) |

### 3.10 Table usage by layer (from grep)

- **Client-side direct (browser, RLS):** `events`, `tables`, `guests`, `shapes`, `floorplan_rooms`, `floorplan_templates`, `guest_groups`, `event_shares` (read), `users` (read, plus consent update), `user_onboarding`; RPCs `get_event_by_qr_token`, `search_guests_by_qr_token` (`app/pages/r/[token].vue:450,501`).
- **Nitro server only:** `subscriptions`, `stripe_customers`, `stripe_events`, `event_passes`, `event_invitations`, `import_*`, `mcp_*`, `conversion_log`, `email_events`, `onboarding_status`, `guest_lookup_activity`, `floorplan_import_attempts`.
- **Edge functions (`supabase/functions`):** `users`, `events`, `event_passes`, `event_shares`, `event_invitations`, `email_delivery`, `email_suppressions`, `floorplan_rooms`, `tables`, `guests`; RPCs `consume_rate_limit`, `is_email_suppressed`, `increment_pass_ai_imports`.
- **Guest creation on the web goes through `POST /api/guests`** (`GuestForm.vue:391-397`) so that caps are enforced; guest updates (`GuestForm.vue:400-405`) and deletes (`app/components/events/EventWorkspace.vue:3005,3017`, `app/components/tables/TableList.vue:312`), and table/shape/room writes (`EventWorkspace.vue:2374,2387,2769`, `useFloorplanRooms.ts`), go straight to PostgREST.


---

## 4. Pricing and entitlements

Scope: what the web repo implements today (read from source, nothing executed, Stripe not called). Paths are relative to the web snapshot root. "L" = line number. Items marked **(inferred)** follow from reading two code paths together and were not exercised at runtime.

The model in one paragraph: since the "July 2026 pricing model" there are two independent entitlement sources. (1) A one-time **Event Pass** (`starter` / `standard` / `premium`) stored in `event_passes`, one pass per event, never expires, only a refund revokes it. (2) A **subscription** stored in `subscriptions` (mirrored to `users.subscription_tier` by a trigger); the only one sold is **Pro**, whose internal id is `elite`. `core`, `basic`, `pro` are retired but grandfathered. `free` is not a plan new users can use for their own events; only accounts flagged `users.legacy_free = true` keep a free allowance. A pass never changes `users.subscription_tier` (`shared/billing/plans.ts` L596-606).

### 4.1 Current catalog

Single source of truth: `shared/billing/plans.ts` (`BILLING_PLANS` L61-205, `EVENT_PASSES` L430-513). All prices are USD. Stripe price ids come from runtime config (`nuxt.config.ts` L244-263, `server/billing/plans.ts` L17-41, `server/billing/passes.ts` L17-25).

| Internal id | Display name | Sold today | Price | Stripe env var(s) | Events | Guests per event | Collaborators per event | AI import (guests and floor plan share one flag) | AI hourly attempts / preview guests / rows scanned | Pass lifetime AI cap |
|---|---|---|---|---|---|---|---|---|---|---|
| `starter` (pass) | Starter Pass | Yes | $9.99 one-time | `STRIPE_PRICE_PASS_STARTER` | 1 (the attached event) | 50 | 0 | No | 0 / 0 / 0 | 0 |
| `standard` (pass) | Standard Pass | Yes, `highlighted` | $19.99 one-time | `STRIPE_PRICE_PASS_STANDARD` | 1 | 150 | 0 | Yes | 10 / 500 / 2000 | 20 |
| `premium` (pass) | Premium Pass | Yes | $39.99 one-time | `STRIPE_PRICE_PASS_PREMIUM` | 1 | 500 | 2 | Yes | 25 / 2000 / 2000 | 50 |
| `elite` (plan) | Pro | Yes (only subscription) | $49/month, $490/year | `STRIPE_ELITE_PRICE_ID` or `STRIPE_PRICE_ELITE`; yearly `STRIPE_PRICE_ELITE_YEARLY` | 100 | 1000 | 5 | Yes | 50 / 5000 / 5000 | none (hourly only) |
| `pro` (plan) | Signature | No, legacy | $24/month, $240/year | `STRIPE_PRO_PRICE_ID` or `STRIPE_PRICE_SIGNATURE`; `STRIPE_PRICE_SIGNATURE_YEARLY` | 10 | 500 | 2 | Yes | 25 / 2000 / 2000 | none |
| `basic` (plan) | Essentials | No, legacy | $12/month, $120/year | `STRIPE_BASIC_PRICE_ID` or `STRIPE_PRICE_ESSENTIALS`; `STRIPE_PRICE_ESSENTIALS_YEARLY` | 3 | 150 | 0 | Yes | 10 / 500 / 2000 | none |
| `core` (plan) | Core | No, legacy | $4/month, $40/year | `STRIPE_PRICE_CORE`, `STRIPE_PRICE_CORE_YEARLY` | 1 | 50 | 0 | No | 0 | none |
| `free` (plan) | Free | Never sold; allowance only for `legacy_free` accounts | $0 | none | 1 (legacy) / 0 (everyone else) | 25 (legacy) / 0 | 0 | No | 0 | none |

Other catalog facts:

- **Pass upgrade price** is the list-price difference: starter to standard $10.00, standard to premium $20.00, starter to premium $30.00 (`passUpgradePrice`, L541-544).
- **Pass lifetime AI cap** is `passMaxAiImportsPerEvent` (L588-594), tracked in `event_passes.ai_imports_used`. It applies only when the pass, not a subscription, is what grants AI import.
- **Export gating (PDF, XLSX, QR sign PDF, floor plan PDF):** every definition, including `free`, has `exportPrint: true` (L80, 108, 136, 164, 193, 447, 473, 501). Because `resolveEventEntitlement` ORs the subscription and pass flags (L636), the server checks `if (!entitlement.exportPrint)` in `server/utils/guestExport.ts` L19-23, `server/utils/floorplanExport.ts` L105-113 and `server/utils/qrSignData.ts` L42-48 can never fire with the current catalog. Export is effectively ungated on the web for any event that exists; the real gate is that an unpaid new user cannot own a real event. The client "Available on paid plans" panel (`app/components/floorplan/FloorplanExportModal.vue` L41-50) is unreachable for the same reason.
- **Event sharing flag** (`eventSharing`): true only for `pro`, `elite`, `premium`. It is not checked by the public guest lookup route (`server/api/public/events/[token]/map.get.ts` has no plan or pass check). It is checked only by the MCP lookup-status tool (`server/mcp/plannerQueries.ts` L846-849). Discrepancy: every pass and Pro advertise "Guest QR code (guests scan to find their table)" (L451, 478, 505, 197), so MCP reports lookup as unavailable on Starter/Standard while the website serves it.
- **3D preview:** no entitlement reference anywhere near the 3D viewer (`app/components/events/EventWorkspace.vue` L649-654, L1381-1382). Ungated.
- **Trial:** none for new purchases. `server/api/billing/checkout.post.ts` L181-187 deliberately omits `trial_period_days`. `trialing` is still an entitled status (`isActiveStatus`, L267-269) and the `customer.subscription.trial_will_end` email path remains for old trials.
- **Sample event:** free, capped at 30 guests (`SAMPLE_EVENT_GUEST_CAP`, L399), never needs a pass. DB sample rows are now provisioned only by the iOS Edge Function; the web uses a browser-storage sample (see 2A.11).
- **Yearly fallback:** if a yearly env var is missing, `getStripePriceId` silently returns the monthly price (`server/billing/plans.ts` L37-39).
- **Live prices:** `GET /api/billing/prices` (unauthenticated) reads `unit_amount` from Stripe for the configured subscription prices; the Pro card shows those over the static $49/$490 (`app/pages/subscription.vue` L121-133). Pass prices are always the static catalog numbers.

#### Pricing page copy (verbatim)

Page: `app/pages/subscription.vue` (route `/subscription`, public). SEO title "Plans & pricing"; H1 "Plans &amp; pricing"; subhead "Planning one event? Buy a pass. Planning events for a living? Go Pro." (L1000-1005). Column labels on desktop: "Event Passes · pay once, per event" and "Subscription" (L1270-1275). Mobile chip: "Plan events for a living?" / "Pro covers all your events from $49/month" / "See Pro" (L1256-1264). Footnote: "Passes never expire, so you can plan, export, and revisit your event anytime. Pro is billed monthly or yearly and can be canceled whenever you like." (L1306-1309). Footer: "Questions? Contact support" (L1314-1316).

Pass cards (`app/components/subscription/PassCard.vue`): price renders as `$9.99` with "one-time · per event" beneath and "Up to N guests". The highlighted pass shows the badge "Most Popular". CTA is "Get Starter Pass" / "Get Standard Pass" / "Get Premium Pass", or "Upgrade" with the note "+$10.00 to upgrade from your Starter Pass" when the viewer already holds a lower active pass (`subscription.vue` L313-324).

- **Starter Pass**. Tagline "Everything you need for an intimate event". $9.99. Bullets: "One event, up to 50 guests", "Guest QR code (guests scan to find their table)", "Floor plan editor", "Drag & drop seating", "Export & print floor plans".
- **Standard Pass** (badge "Most Popular"). Tagline "The right size for most weddings". $19.99. Bullets: "One event, up to 150 guests", "Guest QR code (guests scan to find their table)", "Floor plan editor", "Drag & drop seating", "AI guest & floor plan import", "Export & print floor plans".
- **Premium Pass**. Tagline "Big guest lists, planned together". $39.99. Bullets: "One event, up to 500 guests", "Guest QR code (guests scan to find their table)", "Floor plan editor", "Drag & drop seating", "AI guest & floor plan import", "Real-time collaboration (2 collaborators)", "Export & print floor plans".

Pro card (`app/components/subscription/ProCard.vue`): badge "For planners" (or "Current Plan"). Name "Pro". Tagline "One subscription for professional planners and venues". Toggle "Monthly" / "Yearly". Price "$49/month" or "$490/year"; yearly shows "$40.83/mo, billed annually" and the pill "2 months free"; monthly shows "Save 2 months with yearly billing". Bullets: "100 events", "Guest QR code for every event (guests scan to find their table)", "Up to 1000 guests per event", "AI guest & floor plan import", "Real-time collaboration", "Up to 5 collaborators per event", "Priority support". CTA "Go Pro" (guest or free), "Switch to Pro" (legacy subscriber), "Switch to yearly" / "Switch to monthly", or "Current Plan" (`subscription.vue` L953-979). Note under the CTA: "Cancel anytime".

Pass purchase modal (L1329-1435): title "Get the Standard Pass" or "Upgrade your pass"; "Where should this pass apply? One pass covers one event, and it never expires."; targets "Unused Starter Pass" ("Not attached to an event yet · upgrade in place"), each owned event ("No pass yet" / "Currently X" / "Already X"), and "A new event" ("Attach it automatically when you create your event" or "Buy an additional pass for another event"); summaries "One-time payment of $19.99. No subscription, no renewal." and "Upgrading your Starter Pass, so you'll only pay the difference: $10.00 one-time."; buttons "Continue to checkout" / "Upgrade for $10.00".

The MCP one-liners in `shared/mcp/planFeatures.ts` L14-27 (for example "ChatGPT assistant + guest list import & event summaries") are defined but are not rendered by either card component.

#### Pricing copy elsewhere

- `app/pages/index.vue` L32: "You buy a one-time Event Pass per event, with no subscription. Passes start at $9.99, never expire, and include the floor plan editor, drag-and-drop seating, and exports. Planning events for a living? Pro is $49/month for 100 events with collaboration and priority support." L52: "Event Passes are one-time purchases, so there's nothing to cancel. Your pass never expires and your event stays yours. If you subscribe to Pro, you can cancel anytime from your account settings and keep access until the end of your current billing period." Hero chips "Pay once per event, from $9.99" and "Passes never expire" (L248-251); closing line "One-time Event Passes from $9.99. No subscription." (L569).
- `app/pages/features.vue` L55: "Exporting is included with every Event Pass and with Pro."
- `app/pages/wedding-seating-chart-maker.vue` L31-34 and L267-300: band "One wedding. One price." / "A one-time Event Pass. No subscription."; cards Starter "$9.99" "Up to 50 guests", Standard "$19.99" "Up to 150 guests, AI import" (badge "Most popular"), Premium "$39.99" "Up to 500 guests, 2 collaborators"; "Planners: Pro at $49/month or $490/year. See all plans".
- `app/pages/seating-chart-maker.vue` L130: "There is no subscription and no trial that expires."
- `app/pages/help.vue` L85 (FAQ "What are the limits on my pass or plan?") restates the three passes and "Pro subscribers ($49/month) get 100 events with up to 1,000 guests and 5 collaborators each." The Plans & Pricing table (L987-1057) is generated from the catalog: Price, Events, Guests per Event, Collaborators, AI Guest Import, Real-Time Collaboration, Export & Print; followed by "Event Passes are one-time purchases that never expire, and one pass covers one event. Need more room later? Upgrading a pass only costs the price difference."
- `public/llms.txt` L20: "There is no free plan and no free trial. Creating an account costs nothing. Planning and saving a real event takes an Event Pass or a Pro subscription."

### 4.2 Legacy tiers and the `legacy_free` flag

| Retired key | Aliases accepted by `normalizePlan` (L247-255) | Displayed as | What holders keep | What they can change to |
|---|---|---|---|---|
| `core` | `core` | Core | 1 event, 50 guests, no AI, no collaboration | Pro or cancel |
| `basic` | `basic`, `essentials` | Essentials | 3 events, 150 guests, AI import | Pro or cancel |
| `pro` | `pro`, `signature` | Signature | 10 events, 500 guests, AI import, 2 collaborators | Pro or cancel |
| `elite` | `elite` | Pro (was "Elite") | unchanged price and limits; "rename, not a change" (`tests/billing/eventPasses.spec.ts` L125) | n/a |
| `free` | anything unrecognised | Free | only meaningful with `legacy_free` | pass or Pro |

- `LEGACY_PLANS = ['core','basic','pro']`, `VISIBLE_PLAN_ORDER = ['elite']` (L370-386). Checkout accepts only `plan: 'elite'` (`server/utils/billingValidation.ts` L22-28: "Only the Pro subscription can be purchased"). Change-plan accepts only `free` or `elite` (`server/api/billing/change-plan.post.ts` L35-39). Legacy price ids stay mapped, including eight hard-coded sandbox and live price ids in `LEGACY_PRICE_MAP` (`server/billing/plans.ts` L74-91), so the webhook keeps syncing renewals.
- DB enums: `subscription_tier` started as `free/basic/pro` (`supabase/migrations/20240101000000_initial_schema.sql` L2), `elite` added in `20251206000000` and `20251230100000`, `core` added to both `subscription_tier` and `billing_plan` in `20260530000000_add_core_tier.sql`.
- **`legacy_free`** (`users.legacy_free boolean NOT NULL DEFAULT false`, `supabase/migrations/20260530010000_add_legacy_free_flag.sql`): the migration set it to `true` for every account that existed at that moment; new signups get `false`.
  - Legacy free user: may create own events without paying (`canCreateOwnEvents`, L290-292), limited to 1 event and 25 guests (`BILLING_PLANS.free`). A pass they buy still attaches to their next event and raises that event's caps.
  - New user with no purchase: **there is no free plan.** `resolveAccountLimits` (L298-320) returns `events: 0, guestsPerEvent: 0` and the feature list "Buy an Event Pass to plan your own event", "Go Pro if you plan events for a living", "Collaborator access to events shared with you". Such a user can sign up, verify email, use the app shell, explore the auto-provisioned sample event (30 guests, identity immutable), and act as a collaborator on events shared with them. Creating a real event is refused by API and by DB trigger.
  - Discrepancy: the comment in `app/middleware/auth.global.ts` L67-72 says free users get "one real event". That is stale; the pass-first trigger landed afterwards.
- **UI presentation:**
  - Legacy free: banner "You're on our legacy Free plan" / "As a thank-you for being an early member, your Free plan is yours to keep at no cost. It includes 1 event and up to 25 guests per event. Want more guests, AI import, or collaboration? Pick up an Event Pass below, or go Pro if you plan events for a living." (`subscription.vue` L1094-1112).
  - Legacy paid subscriber: summary card "{Plan} Plan" with a "Legacy" pill, interval pill, status pill ("Active", "Trial", "Canceling", "Downgrading", "Payment Issue"), plus "You're on the legacy {Plan} plan. Nothing changes for you. You keep your plan and pricing for as long as you stay subscribed. If you cancel, you can come back on an Event Pass or Pro." (L1190-1203). Cancel modal adds "Your legacy {Plan} plan is no longer sold, so canceling gives it up for good." (L1473-1478).
  - Pass holder with no subscription (`isPassHolderOnly`, `app/pages/account/billing.vue` L90): "No subscription" / "You do not need one. Your Event Passes are one-time purchases and stay active." and a "Your Event Passes" list.
  - New unpaid user: no banner; the pass and Pro cards are the page. If they arrived from a "Create event" click while every pass is already attached, they see "Your pass is still active ... Passes cover one event each, so starting another event means picking up a new pass below." (L1046-1069).
  - A terminated subscription is reported as `free` by `GET /api/billing/me` so no stale "Renews" line appears (`server/api/billing/me.get.ts` L100-110).
- Stale secondary copies of the catalog: `supabase/functions/_shared/billing.ts` L20-22 and `supabase/functions/_shared/email/plans.ts` L58-60 still label `elite` as "Elite" (tagline "Built for professional planners and venues"); `server/emails/templates/onboarding/core.ts` L12 still says "Your 14-day free trial has started"; `.cursor/rules/080-subscriptions-and-gating.mdc` describes only Free/Basic/Pro and a `config/plans.ts` that does not exist; `STRIPE_SETUP.md` L111 lists the plan enum without `core`.

### 4.3 Server-side entitlement computation

**Pure merge function:** `resolveEventEntitlement({ subscriptionTier, passTier, passGuestCap })` in `shared/billing/plans.ts` L622-661. Rule: feature-by-feature best of subscription and pass. Guests = `max(sub, pass)`, collaborators = `max`, booleans = OR, AI caps = whichever has the larger `maxRowsScanned`. `events` always comes from the subscription. `label` names the pass when its cap is at least the subscription's, else "{Plan} plan".

**(a) Per user**

| Function | File | Result |
|---|---|---|
| `getEffectivePlan(plan, status)` | `shared/billing/plans.ts` L282-287 | plan if status is `active`/`trialing`, else `free` |
| `GET /api/billing/me` | `server/api/billing/me.get.ts` | display state; plan kept while `past_due`; includes `legacyFree`, `interval`, `pendingPlan` |
| `GET /api/billing/entitlement` | `server/api/billing/entitlement.get.ts` L52-103 | `hasAccess` + reason, checked in order `subscription`, `pass` (any unrefunded pass), `legacy`, `collaborator` (any `event_shares` row for the email), `none` |
| `resolveEventCreationGate(admin, userId)` | `server/utils/eventCreationGate.ts` L43-108 | may the user create an event now; precedence pass, subscription, legacy; returns all unattached passes oldest first |
| `getMcpBillingContext` | `server/mcp/billingContext.ts` L40-90 | `effectivePlan = max(subscription plan, best pass mapped starter→core, standard→basic, premium→pro)` |
| `get_user_plan`, `has_active_subscription` (SQL) | `supabase/migrations/20260822170000_security_and_query_hardening.sql` L26-79 | self-or-service-role helpers reading `users.subscription_tier` / `subscriptions.status` |
| `sync_subscription_to_users` trigger `on_subscription_change` | `supabase/migrations/20251230000000_fix_enum_casting.sql` L7-37 | copies plan to `users.subscription_tier` only while active/trialing, else `free` |

**(b) Per event**

| Function | File | Notes |
|---|---|---|
| `getEventEntitlement(event, eventId)` | `server/utils/eventEntitlement.ts` L46-85 | service role; uses the **owner's** `subscriptions` row plus the event's unrefunded pass. This is what makes a collaborator inherit the owner's entitlement |
| `getImportEntitlement(client, { userId, eventId, callerEmail, admin })` | `server/utils/importEntitlement.ts` L171-223 | max of the **caller's** subscription, the caller's best pass on any event, and the target event's pass (read with service role only if the caller is owner or an `editor` share, L99-123) |
| `getMcpEventEntitlement` | `server/mcp/eventEntitlement.ts` | owner subscription plus pass; sample event treated as `elite`; legacy free owner with nothing paid treated as `core` |
| `event_collaborator_limit(p_event_id)` (SQL) | `supabase/migrations/20260822100000_mcp_atomic_entitlements.sql` L345-370 | greatest of owner subscription (`pro` 2, `elite` 5, active/trialing only) and pass (`premium` 2) |
| `event_has_active_pass(p_event_id)` (SQL) | `20260822170000...` L86-122 | unrefunded pass exists, visible only to owner, collaborators, service role |
| `GET /api/events/:eventId/pass` | `server/api/events/[eventId]/pass.get.ts` | lets collaborators read the event's pass for client gates |

**Enforcement points**

- **Event creation:** `server/api/events.post.ts` L58-65 returns 403 "An Event Pass is required to create your event. Pick a pass sized to your guest list to get started." When the gate reason is not `pass`, events without an unrefunded pass are counted against `plan.events` (L70-96): "You've reached the limit of N event(s) on the X plan. Buy an Event Pass for this event or upgrade to create more." Sample events never count. DB backstop: trigger `events_creation_entitlement` running `enforce_event_creation_entitlement()` (latest body in `supabase/migrations/20260806130000_entitlement_before_pass_claim.sql`): service role exempt; order is (1) active/trialing non-free subscription, (2) claim oldest unattached unrefunded pass, (3) `legacy_free`, else raise `EVENT_PASS_REQUIRED`.
  - Discrepancy **(inferred)**: the API gate checks pass first while the trigger checks subscription first. A subscriber holding an unattached pass gets gate reason `pass`, skips the event-count check, and the trigger then allows the insert on the subscription without consuming the pass. The plan's event allowance can be exceeded this way, and the create form promises "It attaches to this event automatically" when it will not.
  - The trigger does not enforce event counts for subscribers or legacy accounts ("plan allowances stay enforced in the API layer", `20260704140000_pass_first_purchase.sql` L110-111). A client writing to PostgREST directly, which is how the iOS app talks to Supabase, is not held to the 1/3/10/100 event caps by the database. Only the MCP RPC `mcp_create_event` enforces counts in SQL (L49-75, L103-116 of the atomic migration).
- **Guest cap on single insert:** `server/api/guests.post.ts` L73-102, 403 at L123-132. Sample: 30. If the event has a pass, the pass cap is used on its own. Otherwise the owner's `users.subscription_tier`. Discrepancy: this is "pass wins", not "better of the two", so a Pro owner's event that also carries a Starter Pass is capped at 50 here while the import path would allow 1000.
- **Guest cap in the database:** only the sample cap exists (trigger `guests_sample_cap` → `enforce_sample_guest_cap()`, 30 rows). There is no trigger enforcing pass or plan guest caps on real events. Direct PostgREST inserts are uncapped at the DB level.
- **Guest cap on import:** `server/api/import/commit.post.ts` L208-220, `server/api/import/execute.post.ts` L593-601 and `server/api/events/[eventId]/import/names/commit.post.ts` L76 use `getImportEntitlement().guestsPerEvent`. The cap counts only guests the file would add (`server/import/guestCap.ts`). Messages: "Your Standard Pass is full at 150 guests, so the N new guests in this file could not be added. Remove guests you no longer need or upgrade to add more."
- **File import as a whole is gated on `aiImport`:** `import/analyze`, `import/execute`, `import/names`, `import/confirm` and `events/:id/import/names/preview` return 403 ("Your current plan does not include guest import.") when `aiImport` is false (for example `server/api/import/analyze.post.ts` L161-169, `confirm.post.ts` L83). The two `commit` endpoints apply only the guest cap. Starter, Core and legacy Free users on the web get manual entry only (`app/components/guests/GuestImportModal.vue` L35-39 swaps in `ManualGuestEntry`, header "Type or paste guest names below").
- **AI floor plan import:** `server/api/events/[eventId]/floorplan/ai-import.post.ts` L119-128 (403 `plan_no_ai`), pass lifetime cap L133-157 (403 `pass_ai_cap_reached`, "This event has used all 20 of its AI imports."), hourly limiter L159-166, atomic `increment_pass_ai_imports` RPC after a non-cached analysis L221. Each attempt is logged to `floorplan_import_attempts`.
  - Discrepancy: the web **guest** import endpoints never read or increment `ai_imports_used`. Only the web floor plan endpoint and the two edge functions (`supabase/functions/ai-import-guests/index.ts` L99-105, L184; `ai-import-floorplan/index.ts` L136-142, L205) apply the 20/50 lifetime cap.
- **AI hourly rate limit:** `createAiImportRateLimiter` (`server/utils/aiImportRateLimit.ts`), per user per clock hour, max from `aiImportCaps.maxAttemptsPerHour` (10/25/50). Backends in order: Upstash/Vercel KV, Supabase RPC `consume_ai_import_rate_limit`, in-memory. Used by floor plan AI import and `import/names/preview.post.ts` L134 only.
- **Exports and QR sign:** the three `exportPrint` checks listed in 4.1 (never trip today). Routes: `guests/export.pdf.get.ts`, `guests/export.xlsx.get.ts`, `floorplan/export.pdf.post.ts`, `qr-sign.pdf.post.ts`, and the Canva hand-off (`server/api/canva/start.post.ts`).
- **Public guest lookup page (`/r/...`):** no entitlement check.
- **Collaboration:** `server/api/events/invite.post.ts` L74 calls RPC `create_event_invitation_enforced`, which raises `COLLABORATION_NOT_INCLUDED` / `COLLABORATOR_LIMIT_REACHED`; `accept_event_invitation` re-checks at accept time. Direct inserts into `event_invitations` are revoked for `anon` and `authenticated` (atomic migration L414-418). This is the one cap that is fully DB-enforced for web and native alike. Pending invites count toward the limit.
- **MCP:** `assertEventPaidAccess` (`server/mcp/eventEntitlement.ts`), per-tool minimum plan `TOOL_MIN_PLAN` (`shared/mcp/tierTools.ts` L83-113), RPCs `mcp_create_event` and `mcp_import_guest_names(p_event_id, p_names, p_guest_cap)` which truncates to remaining capacity under an advisory lock.

### 4.4 Event passes in depth

- **Table** `event_passes` (`supabase/migrations/20260703090000_event_passes.sql`): `event_id` UNIQUE and nullable since `20260704140000`, `user_id`, `tier` enum `event_pass_tier`, `guest_cap`, `amount_paid_cents` (running total including upgrades), `currency`, `provider` CHECK IN (`'stripe'`,`'apple'`) default `'stripe'`, `stripe_payment_intent_id`, `stripe_checkout_session_id` UNIQUE, `apple_transaction_id` UNIQUE, `purchased_at`, `refunded_at`, `ai_imports_used`. RLS: buyer can SELECT own rows; no client writes. `ON DELETE CASCADE` from events, so deleting an event destroys its pass; the UI warns "Deleting the event also removes the pass, and it cannot be moved to another event afterwards." (`app/utils/eventPassWarning.ts` L28-31).
- **Ledger** `event_pass_payments` (atomic migration L624-650): one row per charge, `stripe_payment_intent_id text not null unique`, `target_tier`, `amount_paid_cents`, `is_base`, `refunded_at`, `voided_at`. Service role only.
- **Lifecycle:**
  1. *Purchase.* `POST /api/billing/purchase-pass` with `{ passTier, eventId?, passId? }`. No ids = unattached pass (the pass-first default). `eventId` = buy for, or upgrade the pass on, an owned non-sample event. `passId` = upgrade a specific unattached pass. A checkout reservation is taken through RPC `reserve_event_pass_checkout` (35-minute row in `event_pass_checkout_reservations`; second attempt gets 409 "A pass checkout is already open for this event. Complete it or try again in 30 minutes."). Buying several unattached passes is allowed and not reserved.
  2. *Fulfilment.* Webhook `checkout.session.completed` with `mode=payment` calls RPC `record_event_pass_checkout`, which inserts the pass (or upgrades or re-purchases it) and the ledger row in one transaction, idempotent on payment intent or session id.
  3. *Unassigned.* Row has `event_id IS NULL`. Shown as "Not assigned to an event yet" with a "Create event" button (`app/components/subscription/OwnedPassesList.vue`).
  4. *Claimed.* On event insert the trigger attaches the **oldest** unattached pass. The create form shows "Your Standard Pass is ready. It attaches to this event automatically when you create it, with no extra checkout step. Covers up to 150 guests." or a "Pass for this event" picker when several are unused (`app/components/events/EventForm.vue` L28-46).
  5. *Swap.* If the form sent `pass_id`, `server/api/events.post.ts` L139-185 detaches the trigger's pick and attaches the chosen pass using the service role (best effort, restores on failure). Native clients use RPC `swap_event_pass(p_event_id uuid, p_pass_id uuid)` (`supabase/migrations/20260806120000_swap_event_pass_rpc.sql`), `SECURITY DEFINER`, granted to `authenticated`: caller must own the event and the pass, the pass must be unattached and unrefunded, the event must already have a pass, and the swap is refused if the new cap is below the current guest count.
- **Expiry:** never. History in migrations: event date + 90 days (`20260703090000`), then `LEAST(COALESCE(event date, purchase) + 90 days, purchase + 548 days)` ("bounded window", `20260704090000`), then removed in `20260704110000_pass_never_expires_ai_cap.sql` in favour of the per-event AI cap. `isPassActive(refundedAt)` is simply `!refundedAt` (L576-578). The event date is not required at purchase.
- **First-purchase ("pass-first") rule:** `20260704140000_pass_first_purchase.sql`: buy before creating; the sample event is the only free experience; sample guards are trigger `events_sample_rules` → `enforce_sample_event_rules()` (only service role creates samples, `is_sample` immutable, sample name/date/location/slug/QR token immutable) and `guests_sample_cap`.
- **Subscription before pass:** `20260806130000` changed the trigger so an active subscriber's unattached pass is not consumed.
- **Upgrade (pay the difference):** Checkout line item is ad-hoc `price_data` named "{Target} upgrade" for the difference in cents (`purchase-pass.post.ts` L229-241), metadata `upgrade_from`. The RPC moves `tier` and `guest_cap` up and adds to `amount_paid_cents`. Downgrades and same-tier purchases are rejected ("This event already has a Standard Pass", `PASS_UPGRADE_REQUIRED`). There is no pass-to-Pro credit.
- **Guest count exceeds the pass:** adding is blocked (403 "You've reached the 150-guest cap of your Standard Pass. Upgrade the pass to add more guests."); the guest form shows "Guest limit reached" / "This event has 150/150 guests on the Standard Pass." with an "Upgrade Plan" link (hidden on Premium). Nothing is deleted or locked if an event ends up over cap (for example after a partial refund lowers the tier). Sample carry-over drops the overflow: "N guests did not fit this pass's 50 guest limit and were left out." (`app/pages/events/new.vue` L170).
- **Refund:** RPC `refund_event_pass_payment(p_payment_intent_id, p_refunded_at)`. Refunding the base charge voids later upgrade charges and sets `event_passes.refunded_at`. Refunding only an upgrade charge drops the pass to the highest remaining paid tier and resets `guest_cap` to 50/150/500. A re-purchase on a refunded row revives it.

### 4.5 Stripe flows

Stripe API version `2025-11-17.clover` (`server/utils/stripe.ts` L18).

- **Pro checkout** `POST /api/billing/checkout` body `{ plan: 'elite', interval?: 'month'|'year', attribution? }`: `mode: 'subscription'`, one line item, `allow_promotion_codes: true`, `automatic_tax` on, `billing_address_collection: 'required'`, `tax_id_collection` on, `customer_update { address: 'auto', name: 'auto' }`, `client_reference_id = user.id`, metadata `{ user_id, tier, interval, ...attribution }` on both session and `subscription_data`, `success_url = {site}/subscription?session_id={CHECKOUT_SESSION_ID}`, `cancel_url = {site}/subscription` (L160-189). The customer is found by stored id, then by email, then created; stale ids are cleared.
- **Pass checkout** `POST /api/billing/purchase-pass`: `mode: 'payment'`, same tax and address settings and URLs, `expires_at` now + 31 minutes, metadata `{ user_id, pass_tier, event_id?, pass_id?, upgrade_from?, ...attribution }` on session and `payment_intent_data` (L251-273). Attribution is up to 30 string fields (GCLID, UTMs, GA ids), each at most 490 chars.
- **Return handling:** `GET /api/billing/checkout-purchase?session_id=cs_...` verifies `client_reference_id`, `status === 'complete'`, `payment_status === 'paid'` and returns `{ transactionId, product, kind, upgraded, eventId }`. It is read-only; fulfilment stays in the webhook. The page then calls `/api/billing/sync`, re-reads passes and polls about 10 seconds (`app/utils/passPurchaseReturn.ts`). States: `needs_event` → toast "Pass purchased! Now let's create your event." and redirect to `/events/new`; `ready` → "Event Pass purchased! Your event is ready to plan."; `pending` → "Your payment went through ... you do not need to pay again" with a Refresh button and support email. Subscription: "Subscription activated! Welcome aboard."
- **Customer portal** `POST /api/billing/portal`: `billingPortal.sessions.create({ customer, return_url: {site}/subscription })`. Creates a Stripe customer if the user has none.
- **Change plan** `POST /api/billing/change-plan` body `{ plan: 'free'|'elite', interval?, changeTiming? }`. To `free`: cancel at period end (default) or immediately. No Stripe subscription: returns `{ requiresCheckout: true }`. Upgrade or monthly→yearly: immediate `subscriptions.update` with `proration_behavior: 'create_prorations'` (or `'none'` while trialing, preserving `trial_end`), `cancel_at_period_end: false`. Downgrade or yearly→monthly: a Subscription Schedule with two phases, `end_behavior: 'release'`; the DB keeps the current plan and stores `pending_plan` and `pending_plan_period_end`.
- **Preview upgrade** `POST /api/billing/preview-upgrade` body `{ plan, interval? }` (schema still accepts all five plan ids, unlike change-plan). No subscription: returns full price and `requiresCheckout: true`. Otherwise `invoices.createPreview` with `create_prorations`; `amountDue` = sum of proration lines (plus lines starting within an hour) including per-line tax, floored at 0. Returns `amountDue`, `newMonthlyAmount`, `currency`, `periodEnd`, `description` ("You'll be charged the prorated difference for Pro", "You have credit from your current plan - no charge today", "Your free trial continues — no charge until it ends"). Falls back to a tax-less preview on `customer_tax_location_invalid`. No pass purchase is credited toward Pro.
- **Cancel** `POST /api/billing/cancel` `{ when: 'period_end'|'immediate' }`: releases any schedule, then sets `cancel_at_period_end: true` or cancels. No proration or refund is issued. **Resume** `POST /api/billing/resume`: clears `cancel_at_period_end` while the period has not ended.
- **Sync** `POST /api/billing/sync`: lists the customer's most recent Stripe subscription and upserts `subscriptions`; if the customer has none it writes `plan: 'free', status: 'active'` (L82-99).
- **Invoices** `GET /api/billing/invoices`: last 24 paid Stripe invoices with hosted URL and PDF, plus the upcoming invoice. Pass purchases create no invoices: "Event Passes are one-time purchases, so they do not create invoices here. ... Need a receipt? Email support@aseatawaits.com." (`app/pages/account/billing.vue` L374-378). The webhook sends no pass confirmation email.
- **Refunds:** no refund API and no in-product refund button. Refunds are issued by hand in the Stripe dashboard; the `charge.refunded` webhook revokes or downgrades the pass. Subscription charge refunds have no handler. Policy sources disagree:
  - `STRIPE_SETUP.md` L176-182: "Unused passes — no guests seated, event not yet held — are fully refundable anytime, no questions asked. Used passes are refundable at our discretion."
  - `server/utils/legal/termsContent.ts` L117: "Refunds: Fees are non-refundable except where required by law or expressly stated at purchase."
  - No money-back guarantee or refund wording appears on the pricing, marketing or help pages ("refund" exists only as a help search keyword, `app/pages/help.vue` L120).
- **Webhook** `POST /api/stripe/webhook` (`/api/billing/webhook` delegates to the same handler):

| Event type | Effect |
|---|---|
| `checkout.session.completed` | `payment` mode: upsert `stripe_customers`, `record_event_pass_checkout`, server-side GA4 purchase conversion, MCP tier sync. `subscription` mode: upsert customer, retrieve subscription and upsert it |
| `checkout.session.expired` | `release_event_pass_checkout` |
| `customer.subscription.created`, `.updated`, `.deleted`, `.paused`, `.resumed`, `.pending_update_applied`, `.pending_update_expired` | upsert `subscriptions` by `user_id` (plan from price id, status, period, cancel flags, trial end, clears pending plan); onboarding email when active/trialing; purchase conversion on first activation only |
| `customer.subscription.trial_will_end` | sync, then send "Your {Plan} trial ends in 3 days" (failure returns non-200 so Stripe retries) |
| `invoice.payment_succeeded` | payout audit milestones |
| `invoice.payment_failed` | refresh the subscription from Stripe |
| `invoice.finalized`, `payment_intent.succeeded`, `payment_intent.payment_failed` | accepted, no action |
| `charge.refunded` | `refund_event_pass_payment`; throws (forcing a retry) if the charge carries pass metadata but no ledger row exists yet |

- **Idempotency:** two-phase claim in `stripe_events` (insert with `processed_at = null`, `processing_started_at`, `attempt_count`; unique violation `23505` means inspect: already processed → 200; in flight under 5 minutes → 200 "processing"; otherwise reclaim). Failures reset the claim, store `last_error`, and return 500 so Stripe retries (L86-141, L795-822). Pass fulfilment is additionally idempotent in SQL.
- **Payout audit fields** (`supabase/migrations/20260606092400_add_stripe_payout_audit_fields.sql`): `subscriptions.stripe_created_at`, `first_paid_invoice_id/_at`, `second_paid_invoice_id/_at`, `last_paid_invoice_id/_at`, written only for subscription invoices with `amount_paid > 0`. Used by `server/services/marketing/revenue.ts` and `priceCatalog.ts`. Pass revenue has no equivalent milestone columns.

### 4.6 Client gating

- **Global route gate:** none for paid status. `app/middleware/auth.global.ts` only enforces login and email verification. `useEntitlement().checkEntitlement` (2-minute cache, fail-open) and the `require-plan` / `require-active` middlewares exist but no page or middleware uses them; only `useEntitlement().invalidate` is called after purchases. `PlanCard.vue`, `SubscriptionComparisonChart.vue` and `UsageSummary.vue` are not imported anywhere.
- **`useSubscription()`** (`app/composables/useSubscriptionGate.ts`): reads `/api/auth/session`; exposes `currentTier` (the viewer's `users.subscription_tier`), `plan`, `plans`/`TIERS`, `legacyFree`, `canCreateOwnResources` (`tier !== 'free' || legacyFree`), `checkLimit(feature, count)`, `refresh`, `pending`, `ready`. It is subscription-only and blind to passes.
- **`useEntitlements()`**: `effectivePlan`, `limits`, `canCreateEvent(n)`, `canUseAiImport`, `canUseCollaboration`, `canExportPrint`, `canShareEvents`, `maxEvents`, `maxGuestsPerEvent`, `maxCollaboratorsPerEvent`, `aiImportCaps`, `requiresPlan`, `checkGuestLimit`, `checkEventCollaboratorLimit`, `getUpgradeMessage`, `getMinimumPlanFor`, `hasPaymentIssue`, `paymentIssueMessage`. Also pass-blind. Messages: "AI Guest Import is available with a Standard Pass or higher, or the Pro plan.", "Real-time collaboration is available with a Premium Pass or the Pro plan.", "Export & print is included with any Event Pass, or the Pro plan.", "Event sharing is available with a Premium Pass or the Pro plan." `getMinimumPlanFor('export_print')` still returns `basic` (stale).
- **`useEventPass(eventId)`**: `{ pass, loaded, load, passLabel }` from `/api/events/:id/pass` with three retries. Event-scoped components merge it with `currentTier` through `resolveEventEntitlement` (`EventWorkspace.vue` L757-761, `GuestForm.vue` L253-261, `GuestImportModal.vue` L121-129, `FloorplanAiImportModal.vue` L411-415). Caveat: they merge the pass with the **viewer's** tier, while the server uses the **owner's**, so a collaborator on a Pro owner's pass-less event sees free-tier gates in the UI.
- **`useCanCreateEvent()`**: `check`, `resolve`, `prefetch`, `invalidate`, `goCreateEvent` over `/api/billing/can-create-event` (60-second cache, fail-closed). Not allowed → `/subscription?from=create-event`. Check failed → toast "We could not check your account just now. Check your connection and try again." `/events/new` repeats the check and redirects to `/subscription`.
- **`useBilling()`**: state from `/api/billing/me` plus actions `startCheckout`, `purchasePass`, `openPortal`, `changePlan`, `cancel`, `resume`, `sync`.
- **Nudges and paywall copy:** `UpgradeNudge.vue` default "Upgrade to unlock this feature" with an "Upgrade" link; used once, "More collaborators than plan allows" (`EventWorkspace.vue` L190-194). Event form: "Event limit reached" / "You've reached the limit of N event(s) on the X plan. Buy an Event Pass for this event or upgrade your plan." Floor plan AI import: "AI floor plan import is included with Standard and Premium Event Passes, and with Pro." QR sign: "Printing the sign comes with any Event Pass." with button "See Event Passes". Collaborators page: "Your current plan doesn't include collaboration. Get a Premium Pass or go Pro". Sample tour: "pick a one-time Event Pass sized to your guest list (from $9.99, no subscription)".
- **Redirect targets:** always `/subscription` (optionally `?from=create-event`, `?pass=<tier>`, `?checkout=elite&interval=`, `?upgrade=`, `?payment_issue=`). Guests choosing a product go to `/signup?redirect=...` and the choice reopens after verification. `shared/mcp/subscriptionUpgrade.ts` L13 points MCP users at `https://aseatawaits.com/pricing`; no `/pricing` page or redirect exists in this repo (unverified whether the host redirects it).

### 4.7 How purchases made on other platforms would be seen

Repo-wide search (excluding `package-lock.json`) for `apple`, `iap`, `app_store`, `app store`, `storekit`, `revenuecat`, `original_transaction`, `provider`, `platform`, `source`.

**Exists:**

- `event_passes.provider` (`'stripe'` | `'apple'`) and `event_passes.apple_transaction_id` (migration `20260703090000` L24-27).
- In the generated types only (`shared/types/database.types.ts`): `subscriptions.provider`, `subscriptions.apple_environment`, `subscriptions.apple_original_transaction_id`, `subscriptions.apple_product_id` (L1785-1801) and a table `apple_notification_log` (L63-88). **No migration in this repo creates them**, so that schema was applied from elsewhere. Conversely the types do not contain `event_pass_payments` or `event_pass_checkout_reservations`, so the types file and the migrations folder are out of step in both directions.
- Legal copy: Terms section 11 "Purchases through the Apple App Store: Purchases made in our iOS app (including Event Passes and Subscriptions) are billed and processed by Apple ... refunds for App Store purchases are handled by Apple" (`server/utils/legal/termsContent.ts` L112); privacy policy names Apple as a payment processor (`server/utils/legal/privacyContent.ts` L55, L137, L540).
- `server/api/admin/pass-usage.get.ts` returns `provider` and its header says the snapshot doubles as consumption data for Apple `CONSUMPTION_REQUEST`. `STRIPE_SETUP.md` L203 labels this "Apple IAP (future)".
- `swap_event_pass` exists specifically for native clients.

**Does not exist in the web repo:** any StoreKit or App Store Server verification code, any Apple notification handler (edge functions here are only `ai-import-floorplan`, `ai-import-guests`, `provision-sample-event`, the invitation and email functions and `resend-webhook`), any RevenueCat reference, any `platform` or `source` column for purchases, and any branch on `provider` in web logic or UI. `provider` is read in exactly one place (the admin snapshot).

**Consequences:**

- Entitlement is read from `subscriptions.plan/status` and `event_passes` rows, never from Stripe, so an Apple-origin row is honoured automatically by every web gate.
- The billing UI assumes Stripe **(inferred)**. For an Apple Pro subscriber the page would show "Pro Plan · Monthly" regardless of real cadence (`getIntervalFromPriceId(null)` returns `month`), "Manage Billing" opens a Stripe portal and creates a Stripe customer, "Cancel Plan" returns "No active subscription to cancel" without cancelling anything, and toggling the interval leads to `requiresCheckout` and a second, Stripe, subscription.
- `POST /api/billing/sync` writes `plan: 'free'` when the user's Stripe customer has no Stripe subscription, and the pricing page calls it on every Stripe return, including pass purchases. An Apple subscriber who has a Stripe customer could have their subscription row reset **(inferred)**.
- `event_pass_payments.stripe_payment_intent_id` is NOT NULL, so Apple pass purchases cannot be in the ledger. A web (Stripe) upgrade of an Apple-bought pass would be the only ledger row; refunding that upgrade would leave zero remaining rows and mark the whole pass refunded **(inferred from `refund_event_pass_payment`)**. The upgrade also leaves `provider = 'apple'`.
- Web pass-upgrade pricing is the Stripe list-price difference; nothing reconciles it with App Store price tiers.

### 4.8 Rate limits and admin

| Endpoint | Limit | Source |
|---|---|---|
| `POST /api/billing/checkout` | 5 per user per minute | `checkout.post.ts` L46 |
| `POST /api/billing/purchase-pass` | 5 per user per minute, plus the global IP limit | `purchase-pass.post.ts` L53 |
| `POST /api/billing/portal` | 5 per user per minute | `portal.post.ts` L31 |
| `POST /api/billing/change-plan` | 5 per user per minute | `change-plan.post.ts` L63 |
| `POST /api/billing/resume` | 5 per user per minute | `resume.post.ts` L41 |
| `POST /api/billing/cancel` | 3 per user per minute | `cancel.post.ts` L41 |
| `preview-upgrade`, `sync`, `invoices`, `me`, `prices`, `passes`, `entitlement`, `can-create-event`, `checkout-purchase`, `admin/pass-usage` | no dedicated limit; global 120 requests per IP per minute | `server/middleware/rate-limit.ts` |
| `/api/stripe/webhook`, `/api/billing/webhook` | exempt (signature verified) | same file |
| AI import | 10 / 25 / 50 per user per hour by tier. The limiter is only wired into `server/api/events/[eventId]/floorplan/ai-import.post.ts:10` and `server/api/events/[eventId]/import/names/preview.post.ts:22`; the guest import wizard endpoints under `/api/import/*` that the UI calls do not use it (see 2A.3) | `server/utils/aiImportRateLimit.ts` |

`enforceBillingRateLimit` (`server/utils/billingRateLimit.ts`) uses in-memory fixed 60-second buckets, so on serverless the limit is per instance and best effort. Each of `preview-upgrade`, `sync` and `invoices` calls Stripe without a per-user limiter.

**Admin:** one admin endpoint, `GET /api/admin/pass-usage?eventId=<uuid>`. It requires `users.is_owner = true` on the caller (403 otherwise). `is_owner` is a boolean defaulting to false, added in `supabase/migrations/20260718170000_add_users_is_owner.sql`, described as marking "the app owner's account"; it must be set by hand. The endpoint is advisory: it returns the pass (tier, cap, amount, currency, provider, payment intent, session id, purchased and refunded timestamps), usage counts (guests, seated, tables, collaborators plus invites, AI imports used and cap) and `verdict: 'unused' | 'used'` with the signals that tripped it. It never issues a refund.

### 4.9 Discrepancies and risks to carry into the gap analysis

1. Export is effectively ungated on the web (`exportPrint` true for every tier), while copy says it "is included with every Event Pass and with Pro".
2. Guest caps and subscriber event-count caps are API-only on the web; the database enforces only pass-or-subscription-or-legacy at event creation, the 30-guest sample cap, and collaborator limits.
3. Pass-versus-subscription precedence differs between `resolveEventCreationGate` (pass first) and the DB trigger (subscription first).
4. `guests.post.ts` uses the pass cap alone when a pass exists; every other path uses the better of pass and subscription.
5. The 20/50 lifetime AI cap is applied by the web floor plan endpoint and both edge functions but not by web guest import.
6. All spreadsheet import is behind `aiImport` on the web; Starter, Core and legacy Free get manual entry only.
7. Refund policy differs between `STRIPE_SETUP.md` (unused passes refundable, no questions asked) and the Terms (non-refundable); the product pages say nothing.
8. Web billing actions (`sync`, portal, cancel, interval switch) assume Stripe and can misreport or overwrite Apple-origin subscription state; the pass ledger cannot represent Apple purchases.
9. `elite` is "Pro" on the web but still "Elite" in edge-function and welcome-email copy; the Core onboarding email still promises a 14-day trial.
10. MCP reports guest lookup as unavailable below Premium/Signature, while the pricing cards promise a guest QR code on every pass.
11. Pass purchases have no invoice, no in-app receipt and no confirmation email from the app.


---

## 5. Analytics

All paths are relative to the web snapshot root. Line numbers refer to the snapshot as read.

The web runs three analytics layers: PostHog (product analytics, session replay, exceptions), Google Ads + GA4 via one `gtag.js` (ad conversion measurement), and a server-side GA4 Measurement Protocol sender with a Postgres audit table. All three are opt-in behind one cookie banner. There is one unified client wrapper (`useAnalytics().qualify`) that sends each domain event to both PostHog and gtag.

### 5a. PostHog setup

| Item | Value | Source |
|---|---|---|
| SDK | `posthog-js` `^1.422.5` (npm build, client only) | `package.json:46`, `app/plugins/posthog.client.ts:1` |
| Project key variable | env `NUXT_PUBLIC_POSTHOG_KEY` -> `runtimeConfig.public.posthogKey` (default `''`) | `nuxt.config.ts:231`, `.env.example:120-121`, read at `app/plugins/posthog.client.ts:22` |
| Key literal in source | The client key is NOT hard-coded. A project key IS hard-coded in a SQL trigger: `phc_EGe7bvfazPj7tt866tUDWWtdQALDrj9AZ70T4MEte5M` | `supabase/migrations/20260810230735_analytics_consent_gate.sql:37`. `.gitleaksignore:5-7` describes it as the public ingestion key "already shipped in the client bundle" (so presumably the same project as the web client; the snapshot cannot prove equality). |
| API host | env `NUXT_PUBLIC_POSTHOG_HOST` -> `runtimeConfig.public.posthogHost`, default `/ingest`; plugin falls back to `/ingest` | `nuxt.config.ts:232`, `.env.example:123-125`, `app/plugins/posthog.client.ts:23,31` |
| Reverse proxy | Nitro route rules: `/ingest/static/**` -> `https://us-assets.i.posthog.com/static/**`; `/ingest/**` -> `https://us.i.posthog.com/**` | `nuxt.config.ts:180-187` |
| UI host | `https://us.posthog.com` (US cloud) | `app/plugins/posthog.client.ts:32` |
| Direct ingest endpoint used by the DB trigger | `https://us.i.posthog.com/i/v0/e/` | `supabase/migrations/20260810230735_analytics_consent_gate.sql:34` |
| Server query credentials | `POSTHOG_PERSONAL_API_KEY`, `POSTHOG_PROJECT_ID` -> `runtimeConfig.posthogPersonalApiKey/posthogProjectId` | `nuxt.config.ts:280-283` |

Init options (`app/plugins/posthog.client.ts:30-59`):

- `capture_pageview: false`. Pageviews are sent manually: `posthog.capture('$pageview', { $current_url: to.fullPath })` in `router.afterEach` (`:66-69`), plus one bare `$pageview` at the moment consent flips to granted (`app/composables/useConsentMode.ts:70`).
- `capture_pageleave: true`.
- `capture_exceptions: true` (PostHog error tracking, `$exception`).
- `persistence`: `'localStorage+cookie'` when `localStorage.asa_consent === 'granted'`, otherwise `'memory'` (`:27-28,39`).
- `opt_out_capturing_by_default: !consented` (`:40`). So a first-time visitor sends nothing until they accept.
- `session_recording.captureCanvas = { recordCanvas: true, canvasFps: 4, canvasQuality: '0.6' }` so the Konva floor plan appears in replays (`:41-58`). The comment records an accepted tradeoff: table names drawn on canvas are visible in replays.
- NOT set anywhere (library defaults apply): `autocapture`, `person_profiles`, `disable_session_recording`, `mask_all_text`/`maskAllInputs`, `cookieless_mode`, `bootstrap`, `loaded`. Searched `app/`, `server/`, `shared/`, `nuxt.config.ts` for `autocapture`, `person_profiles`, `cookieless`, `startSessionRecording`, `stopSessionRecording`: no matches.
- DOM masking is done per element with the `ph-no-capture` class on guest names, table names, event names, collaborator emails and account fields (for example `app/components/tables/TableView.vue:107,319`, `app/components/guests/GuestSidebar.vue:260`, `app/components/layout/MainHeader.vue:58`, `app/pages/account/collaborators.vue:132,319`, `app/components/import/ImportChoiceCombobox.vue:173-177`).
- `window.posthog = posthog` is set explicitly because every custom call site reads the global (`:61-64`). The plugin also provides `$posthog` (`:115`) but no code uses `$posthog` or `usePostHog` (searched: no matches).
- Disabled when: running on the server (`:19`) or the key is empty (`:25`). There is no hostname or environment check for PostHog; localhost captures if a key is configured.
- Feature flags: none. Searched `isFeatureEnabled`, `getFeatureFlag`, `onFeatureFlags`, `feature_flag`: no matches.

Consent gating (`app/composables/useConsentMode.ts`):

- Storage keys `asa_consent` (`'granted'|'denied'`) and `asa_consent_at` (ISO time) in `localStorage` (`:4-5,30-35`).
- Grant: `set_config({ persistence: 'localStorage+cookie' })`, `opt_in_capturing()`, then `capture('$pageview')`, only if currently opted out (`:57-70`).
- Deny/revoke: `opt_out_capturing()`, `set_config({ persistence: 'memory' })`, `reset(true)`, then every `ph_*` key is swept from `localStorage` (`:71-96`).
- The choice is mirrored to `public.users.analytics_consent` (boolean) and `analytics_consent_at` (`:129-140`; columns in `supabase/migrations/20260810230735_analytics_consent_gate.sql:14-19`). On sign-in the browser and profile are reconciled, newest timestamp wins (`:167-201`).
- GPC / Do-Not-Track: `navigator.globalPrivacyControl === true` or DNT `'1'|'yes'` auto-denies locally with `persist: false`, never syncs to the profile, and is never overridden by a stored grant (`:103-109,163-169,231-237`). `app/composables/useGlobalPrivacyControl.ts:14-67` exposes the same detection for UI, and `detectGPCFromRequest` reads `Sec-GPC`/`DNT` headers (`:73-89`).
- Banner: `app/components/ui/CookieConsentBanner.vue` mounted in `app/app.vue:6`, hydrated at `app/app.vue:15-16`. Copy (`:29`): "With your permission, we use cookies for product analytics, session replay, and ad performance measurement. We never use your data to show you ads elsewhere. Change your choice anytime via Cookie Preferences in the footer or your account settings." Buttons "Deny" / "Accept" (`:38-49`). Re-open points: footer (`app/components/layout/MainFooter.vue:7,61`) and Account (`app/pages/account/manage.vue:36,571`).
- The privacy policy text states analytics covers "our website and iOS app", that replays are "WEBSITE ONLY", and "We do not record session replays in the iOS app." (`server/utils/legal/privacyContent.ts:64,184-200`).

### 5b. Every custom PostHog event

There are four emission paths:

1. `useAnalytics().qualify(evt)` (`app/composables/useAnalytics.ts:102-117`): `window.posthog?.capture(name, props)` AND `window.gtag?.('event', name, props)`. Names come from the typed union `QualifiedEvent` (`:19-83`).
2. `fireConversion` in `app/utils/analytics.ts:188-285`: captures `sign_up` / `begin_checkout` / `purchase` in PostHog (`:279-284`) after the gtag sends.
3. Direct `window.posthog.capture(...)` calls (three events, PostHog only, no gtag).
4. A Postgres trigger that posts to PostHog server-side (two events).

No event carries an explicit `platform` property; no super properties are registered.

**Path 1: the `QualifiedEvent` union (39 names; 34 have client call sites)**

| Event | Properties | Call site(s) and trigger |
|---|---|---|
| `event_created` | `event_id` | `app/pages/events/new.vue:186`, after the create form returns the new event row |
| `guest_import_completed` | `event_id`, `guest_count` | NO client call site. Fired only server-side to GA4 (5d) |
| `seating_completed` | `event_id`, `assigned_pct` | NO call site anywhere (also only a type member in `server/utils/conversions.ts:518`) |
| `share_link_generated` | `event_id`, `role?` (`viewer`/`editor`) | NO client call site. Fired only server-side to GA4 (5d) |
| `view_pricing` | `tier?` | NO call site |
| `qr_code_published` | `event_id` | NO call site |
| `signup_completed` | none | `app/pages/auth/verified.vue:249`, when verification status becomes `success` |
| `sample_event_viewed` | `event_id` | `app/components/onboarding/SampleEventBanner.vue:67`, banner mount on the sample event |
| `onboarding_tour_completed` | none | `app/components/onboarding/SampleEventTour.vue:341`, tour finish |
| `onboarding_tour_skipped` | `step` (1-based step index) | `app/components/onboarding/SampleEventTour.vue:333`, tour skip |
| `pass_checkout_started` | `tier`, `event_id` (event UUID, or `pass:<passId>`, or the literal `unattached`) | `app/pages/subscription.vue:494-498`, confirm pass purchase before Stripe redirect |
| `pass_purchase_completed` | declared with none; the call site sends `tier` | `app/pages/subscription.vue:747`, first return from Stripe for a pass (guarded per session id) |
| `sample_app_cta_clicked` | `placement` (`hero`/`pricing`/`closing`) | `app/pages/wedding-seating-chart-maker.vue:28-29`, bound at `:224` (`hero`) and `:338` (`closing`). `pricing` has no caller |
| `sample_import_offered` | `surface` (`pricing`/`create_event`), `tables`, `guests` | `app/pages/subscription.vue:289-294` (pricing mount with a customized sample in browser storage); `app/pages/events/new.vue:133-138` (create-event mount) |
| `sample_import_completed` | `event_id`, `tables`, `guests`, `skipped_guests` | `app/pages/events/new.vue:158-164`, after `/api/events/{id}/import-sample` succeeds |
| `sample_import_declined` | `tables`, `guests` | `app/pages/events/new.vue:196-200`, event created with "bring sample" unchecked |
| `sample_import_failed` | `event_id` | `app/pages/events/new.vue:178` |
| `qr_sign_opened` | `event_id` | `app/components/qr/QrSignModal.vue:64`, modal opens |
| `qr_sign_downloaded` | `event_id`, `size`, `template`, `accent` | `app/components/qr/QrSignModal.vue:119`, PDF downloaded. Value sets in `shared/qrSign.ts:17-31` (sizes `letter,a4,tabloid,poster_18x24,poster_24x36,table_5x7`; 12 templates; accents `plum,sage,navy,terracotta,gold,charcoal`) |
| `qr_sign_canva_clicked` | `event_id`, `size`, `template` | `app/components/qr/QrSignModal.vue:163`, "Edit in Canva" |
| `qr_readiness_shown` | `event_id`, `ready` (bool), `unseated` (int), `issues` (comma-joined kinds: `no_guests,unseated,duplicate_names,duplicate_tables,no_floor_plan`, `shared/qrReadiness.ts:57-111`) | `app/components/qr/ShareEventModal.vue:626-632`, share dialog opens |
| `qr_guest_preview_opened` | `event_id` | `app/components/qr/ShareEventModal.vue:462` |
| `qr_readiness_auto_seat_clicked` | `event_id`, `unseated` | `app/components/qr/ShareEventModal.vue:400` |
| `qr_tablemates_toggled` | `event_id`, `enabled` | `app/components/events/EventWorkspace.vue:1670`, after `events.show_tablemates` saves |
| `guest_map_shown` | `shown` (bool), `has_hint` (bool) | `app/pages/r/[token].vue:347`, public guest page after the map fetch |
| `guest_lookup_submitted` | `outcome` (`found`/`choose`/`none`/`too_short`) | `app/pages/r/[token].vue:398`, guest presses "Find My Table" |
| `auto_seat_applied` | `event_id`, `seated`, `unplaced`, `sample` (bool) | `app/components/events/EventWorkspace.vue:3078-3084`, "Seat the rest" confirmed and at least one guest seated |
| `auto_seat_undone` | `event_id`, `guests` | `app/components/events/EventWorkspace.vue:3097` |
| `sign_up_failed` | `reason`: `password_<length|uppercase|lowercase|number|too_long>` or one of `leaked_password, weak_password, email_taken, blocked_email, verification_email, rate_limited, invalid_email, other` (`app/utils/passwordRules.ts:11-55`) | `app/pages/signup.vue:145`, called at `:155` and `:178` |
| `sample_cleared` | `surface` (`sample_app`/`sample_event`), `tables`, `guests` | `app/pages/seating-chart-maker.vue:81`; `app/pages/events/sample.vue:81` |
| `mobile_event_action` | `action` (`share`/`export`/`edit`/`invite`/`floorplan`/`delete`) | `app/components/events/EventWorkspace.vue:1812`, phone event menu |
| `undo_blocked` | `reason` (`undo_create_seated_table`/`redo_delete_seated_table`) | `app/components/events/EventWorkspace.vue:2367` |
| `save_failed` | `surface`: `event_initial_load`, `details_panel_assign`, `undo_reseat`, `table_move`, `table_delete`, `guest_delete`, `guest_bulk_delete`, `guest_unassign`, `guest_bulk_unassign`, `guest_bulk_assign` | `app/components/events/EventWorkspace.vue:1410`; `:2586` via `saveFailed()` called at `:2354,2612,2885,3006,3018,3029,3035,3106`; `app/components/tables/TableDetailsPanel.vue:297` |
| `guest_import_failed` | `stage` (`upload`/`columns`/`review`/`commit`), `reason` (`timeout, network_error, client_error, file_too_large, unauthorized, rate_limited, server_error, forbidden, conflict, bad_request` or a server-supplied class; `shared/import/importErrors.ts:87-115`) | `app/components/import/SelfImprovingGuestImportWizard.vue:620-623` |
| `guest_import_over_cap` | `event_id`, `kept`, `over` | `app/components/import/SelfImprovingGuestImportWizard.vue:624-627` |
| `pass_purchase_return` | `state` (`ready`/`pending`/`needs_event`, `app/utils/passPurchaseReturn.ts:19`) | `app/pages/subscription.vue:635` |
| `create_gate_failed` | none | `app/composables/useCanCreateEvent.ts:94`; `app/pages/events/new.vue:130` |
| `guest_lookup_error` | `reason` (`network`/`server`) | `app/pages/r/[token].vue:291`, once per outage |
| `canvas_zoom_hint_shown` | none | `app/components/floorplan/FloorplanCanvas.vue:1854`, first time per mount |

**Path 2: conversion events (`app/utils/analytics.ts`)**

| Event | PostHog properties | Call sites |
|---|---|---|
| `sign_up` | `transaction_id` (Supabase user id) | `trackSignup` (`:292-296`): `app/pages/auth/verified.vue:91` (invoked `:248`), `app/pages/auth/pending-verification.vue:126` (invoked via `onEmailVerified` at `:134,166,192`) |
| `begin_checkout` | `transaction_id` (undefined, callers pass none), `plan`, `plan_label` | `trackBeginCheckout` (`:304-314`): `app/composables/useBilling.ts:143` (subscription), `:190` (Event Pass) |
| `purchase` | `transaction_id` (Stripe Checkout Session id, or Stripe subscription id / `upgrade_<uid>_<plan>_<ts>` for in-place upgrades), `plan`, `plan_label` | `trackPurchase` (`:321-331`): `app/pages/subscription.vue:719-722` (return from Stripe, verified by `/api/billing/checkout-purchase`; `transactionId = session.id`, `server/billing/checkoutPurchase.ts:22`), `:874-877` (immediate plan change) |

Dedup: `sessionStorage` key `gtag_conv:<event>:<transaction_id>` (`:74-89`), so a repeat with the same id is dropped for PostHog as well.

**Path 3: direct captures (PostHog only)**

| Event | Properties | Call site |
|---|---|---|
| `sign_up_started` | `method: 'password'` | `app/pages/signup.vue:171-175`, after `signup()` resolves (account created, email unverified) |
| `floorplan_ai_analyzed` | `event_id`, `tables_detected`, `fixtures_detected`, `confidence`, `cached`, `scale_source`, `source_kind`, `upload_kind`, `upload_bytes`, `pdf_pages` | `app/components/floorplan/FloorplanAiImportModal.vue:640-651` |
| `floorplan_ai_applied` | `event_id`, `mode: 'detected'`, `tables`, `shapes` | `app/components/floorplan/FloorplanAiImportModal.vue:677-682` |

**Path 4: database trigger (server-side, any client)**

`trg_posthog_event_created` AFTER INSERT on `public.events` calls `fn_posthog_event_created()` (`supabase/migrations/20260810230735_analytics_consent_gate.sql:21-58`), which uses `pg_net` to POST to PostHog only when `users.analytics_consent` is true for `new.owner_id`.

| Event | Properties | When |
|---|---|---|
| `real_event_created` | `event_id`, `is_sample: false`, `source: 'supabase_trigger'`; `distinct_id = owner_id` | Any insert into `events` with `is_sample` false |
| `sample_event_provisioned` | `event_id`, `is_sample: true`, `source: 'supabase_trigger'` | Any insert with `is_sample` true |

Because this is a table trigger it fires for inserts made by the iOS app too.

Totals: 42 distinct custom event names actually emitted to PostHog (34 + 3 + 3 + 2), plus 5 declared but never fired from the client. SDK-generated events also flow: `$pageview` (manual), `$pageleave`, `$exception`, default autocapture, session replay, and the opt-in event.

### 5c. Identity, person properties, reset

- `identify`: `posthog.identify(userId, {email, name}, {first_seen_at, first_landing_path, first_referrer, first_gclid, first_utm_source, first_utm_medium, first_utm_campaign})` (`app/plugins/posthog.client.ts:74-101`). `distinct_id` is the Supabase user id, never the email (`:7-11`). Second argument is `$set` (`email`, `name` from `user_metadata.full_name`), third is `$set_once`, sourced from stored attribution (5e). It runs from an immediate watcher on the Supabase user (`:103-113`), so it fires on session restore, login, and right after signup. It does not fire specifically on purchase, and no plan or tier person property is ever set.
- `reset`: `posthog.reset(true)` when the user goes from signed-in to null (`app/plugins/posthog.client.ts:108-110`); on logout (`app/composables/useAuth.ts:158`, `app/components/layout/MainHeader.vue:249`); on "switch account" from an invitation (`app/pages/invite/[token].vue:123`); and on consent revoke (`app/composables/useConsentMode.ts:82`).
- `alias`, `group`, `register`/`register_once`, `people.set`, `setPersonProperties`: none. Searched across `app/`, `server/`, `shared/`, `supabase/functions/`, `scripts/`, `tests/`: no matches.

### 5d. Google Ads and GA4

Tag ids and config:

| Purpose | Env var -> runtimeConfig | Default / literal |
|---|---|---|
| Google Ads tag id | `NUXT_PUBLIC_GOOGLE_ADS_ID` -> `public.googleAdsId` | `AW-18182656403` (`nuxt.config.ts:78,233`, `.env.example:145`) |
| Purchase label | `NUXT_PUBLIC_GOOGLE_ADS_PURCHASE_LABEL` -> `public.googleAdsPurchaseLabel` | `''` in config (`nuxt.config.ts:235`); `.env.example:153` shows `KoeVCL-0wNAcEJOjld5D` |
| Sign-up label | `NUXT_PUBLIC_GOOGLE_ADS_SIGNUP_LABEL` -> `public.googleAdsSignupLabel` | empty (`nuxt.config.ts:236`, `.env.example:166`) |
| Checkout label | `NUXT_PUBLIC_GOOGLE_ADS_CHECKOUT_LABEL` -> `public.googleAdsCheckoutLabel` | empty (`nuxt.config.ts:234`, `.env.example:171`) |
| GA4 measurement id | `NUXT_PUBLIC_GA4_MEASUREMENT_ID` -> `public.ga4MeasurementId` and server `ga4MeasurementId` | empty (`nuxt.config.ts:241,295`) |
| GA4 MP secret | `GA4_API_SECRET` -> `ga4ApiSecret` | empty (`nuxt.config.ts:296`) |
| GA4 debug mirror | `GA4_DEBUG=1` | `.env.example:196-204`, read at `server/utils/conversions.ts:278` |
| Google Ads Conversion API | `GOOGLE_ADS_DEVELOPER_TOKEN`, `_CUSTOMER_ID`, `_REFRESH_TOKEN`, `_CLIENT_ID`, `_CLIENT_SECRET` | Declared (`nuxt.config.ts:297-304`) but unused: no reads in `server/`, `app/`, `shared/`; `.env.example:211` says "calling code is not yet wired up" |

Loading: `<script src="/gtag-init.js">` then async `gtag/js?id=<ads id>` (`nuxt.config.ts:65-80`). `/gtag-init.js` is a Nitro route (`server/routes/gtag-init.js.get.ts:19-68`) that defines `dataLayer`/`gtag`, then:

- Consent Mode v2 default: `ad_storage`, `ad_user_data`, `ad_personalization`, `analytics_storage` all `'denied'`, `wait_for_update: 500` (`:38-44`).
- `gtag('set','ads_data_redaction', true)`, `gtag('set','url_passthrough', true)` (`:45-46`).
- `gtag('config', adsId)`; `gtag('config', ga4Id, { send_page_view: true })` when set (`:50-58`).

Consent updates: `gtag('consent','update', {all four: choice})` on accept/deny/hydrate (`app/composables/useConsentMode.ts:37-43,142-150`); `ensureGtagConsentReady` re-applies a stored grant before a conversion fires (`app/utils/analytics.ts:125-151`).

Client gtag events (`app/utils/analytics.ts:233-277`), all with flat `value: 1.0`, `currency: 'USD'` (`:31-32`), plus `transaction_id` when provided:

1. If a label is configured: `gtag('event','conversion', { send_to: '<AW id>/<label>', value, currency, transaction_id })` (`:255-261`).
2. If a GA4 id is configured: `gtag('event', '<sign_up|begin_checkout|purchase>', { send_to: '<G id>', value, currency, transaction_id, plan, plan_label })` (`:263-269`).
3. Else if no label: the named event sent to the bare Ads id (`:270-276`).

Enhanced Conversions: when `userEmail` is passed, the lowercased, trimmed email is SHA-256 hashed in the browser and set with `gtag('set','user_data',{ sha256_email_address })` (`:95-103,240-245`). On `localhost`/`127.0.0.1` gtag is not called; a console mock is logged instead (`:56-59,211-232`). Call sites are the same as Path 2 in 5b. Every `qualify()` event is also sent as a plain `gtag('event', name, props)` with no `send_to` (`app/composables/useAnalytics.ts:110-116`).

Server-side GA4 Measurement Protocol (`server/utils/conversions.ts`): POST `https://www.google-analytics.com/mp/collect?measurement_id=..&api_secret=..` with a 3 s timeout (`:53,360-369`). Body: `client_id`, `non_personalized_ads: true`, `consent: { ad_user_data: GRANTED|DENIED, ad_personalization: 'DENIED' }`, one event with `transaction_id`, `engagement_time_msec: 1`, optional `session_id` (normalized by `shared/analytics/gaSessionId.ts:17-35`), optional `user_data.sha256_email_address` (only when `users.analytics_consent` is true), and diagnostic `user_properties` `gclid`/`gbraid`/`wbraid` (`:291-351`).

| MP event | Extra params | Fired from | Dedup key |
|---|---|---|---|
| `purchase` (`value: 1.0`, `currency: 'USD'`) | `plan` | Stripe webhook, first subscription activation (`server/api/stripe/webhook.post.ts:304-363`) and recorded Event Pass payment (`:440-471`) | Checkout Session id |
| `sign_up` | `method: 'email'` | `server/api/auth/verify.get.ts:139-152`; `server/api/auth/sync-verification.post.ts:145-158`. Claimed once via compare-and-set on `users.signup_conversion_fired_at` (`verify.get.ts:108-129`), released on transient failure (`conversions.ts:199-215`) | user id |
| `event_created` | `tier` | `server/api/events.post.ts:209-221` | event id |
| `guest_import_completed` | `guest_count`, `event_id` | `server/api/import/commit.post.ts:476-504`, only when rows were inserted | import batch id |
| `share_link_generated` | `event_id`, `role` | `server/api/events/invite.post.ts:137-150` | invitation token |

`conversion_log` (`supabase/migrations/20260524000000_conversion_log.sql:15-34`, service-role only): one row per fire with `user_id`, `event_name`, `transaction_id`, `has_gclid`, `has_gbraid`, `has_wbraid`, `has_ga_client_id`, `sent`, `http_status`, `reason`, `validation_messages`, `metadata` (written at `server/utils/conversions.ts:143-181`). `reason` values: `analytics_consent_not_granted` and `ga4_missing_client_id` (purchase only; purchase is skipped rather than sent with a synthetic client, `:425-431`), `ga4_not_configured` (`:281`), `ga4_http_<status>` (`:387`), `ga4_fetch_failed` (`:396`). `sign_up` and the qualified actions still send without consent, using a synthesized `client_id` and no user data (`:284-289,311-319`). Tests: `tests/analytics/purchaseConversion.spec.ts`, `purchaseAttribution.spec.ts`, `gaSessionId.spec.ts`, `gaCheckoutIdentifiers.spec.ts`.

### 5e. Attribution capture

- Captured params (`app/composables/useAttribution.ts:14-28`): `gclid`, `gbraid`, `wbraid`, `gad_source`, `gad_campaignid`, `utm_source`, `utm_medium`, `utm_campaign`, `utm_term`, `utm_content`, `fbclid`, `msclkid`, `ttclid`; plus `captured_at`, `landing_path` (`url.pathname`), `referrer` (`document.referrer`) (`:85-91`).
- When: plugin start and every route change (`app/plugins/attribution.client.ts:9-14`). A write happens only if the URL has at least one tracked param; newer values overwrite older (`useAttribution.ts:80-93`).
- Browser storage: key `asa_attribution` in both `sessionStorage` and `localStorage`, 90-day TTL (`:11-12,37-62`).
- GA identifiers: `_ga` cookie -> `ga_client_id` (`:105-117`); `_ga_<container>` cookie -> `ga_session_id` (`:124-133`); at checkout `gtag('get', <G id>, 'client_id'|'session_id')` with a 1 s timeout and cookie fallback, only when consent is granted (`:140-181`).
- Database: `public.users.gclid, gbraid, wbraid, ga_client_id, ga_session_id, utm_source, utm_medium, utm_campaign, utm_term, utm_content, landing_path, landing_referrer, attribution_captured_at, signup_conversion_fired_at` (`supabase/migrations/20260523000000_user_attribution.sql:15-31`). Written at signup by `POST /api/account/attribution` (`server/api/account/attribution.post.ts:24-37`; first-touch wins for click ids and UTMs, GA ids refresh, `:77-116`) called from `app/composables/useAuth.ts:77-104`. When signup returns no session the same payload is stashed in `auth.users.user_metadata._attribution` (`useAuth.ts:105-116`) and read as a fallback at verification (`server/api/auth/verify.get.ts:73-87`).
- Observation: the client allowlist forwards `landing_referrer` (`useAuth.ts:82-86`) but the stored key is `referrer` (`useAttribution.ts:34,90`), so as written the referrer is not forwarded to `users.landing_referrer`.
- Stripe: the client sends the whole stored attribution object plus `ga_client_id`/`ga_session_id` as `attribution` in the body of `/api/billing/checkout` and `/api/billing/purchase-pass` (`app/composables/useBilling.ts:142-159,189-204`). The server validates it (string map, values up to 490 chars, at most 30 keys, `server/utils/billingValidation.ts:9-16`) and merges it into metadata without overriding base keys: `metadata` and `subscription_data.metadata` for subscriptions (`server/api/billing/checkout.post.ts:147-188`), `metadata` and `payment_intent_data.metadata` for passes (`server/api/billing/purchase-pass.post.ts:205-272`). The webhook resolves attribution from that metadata with a `users` row fallback, never mixing GA client/session pairs (`server/utils/purchaseAttribution.ts:10-19`).

### 5f. Server-side PostHog capture and reads

- Capture: only the `events` insert trigger in 5b Path 4. No Nuxt server code or Edge Function posts to PostHog (searched `posthog` under `server/` and `supabase/functions/`: only `server/services/marketing/posthog.ts` and a privacy-text mention).
- Reads: `server/services/marketing/posthog.ts` runs HogQL against `POST {host}/api/projects/{projectId}/query/` with a Bearer personal API key (`:27-47`). `getTrafficSnapshot(rangeDays = 30)` runs `SELECT count(), count(DISTINCT person_id) FROM events WHERE event = '$pageview' AND timestamp >= now() - INTERVAL n DAY` and a top-10 `properties.$pathname` breakdown by distinct persons (`:61-100`). It returns `configured: false` without credentials. No importer of this module was found (searched `./posthog`, `marketing/posthog`); `server/services/marketing/report.ts:28-37` serves a static snapshot from `shared/marketing/reportData.ts`, and `scripts/generate-marketing-report.ts:288-327` renders those static numbers. `server/services/marketing/liveMetrics.ts` reads Supabase only.

### 5g. Other telemetry

- `conversion_log` (5d).
- Structured console logs for the sign-up conversion: scopes `verify.signup_conversion`, `verify.signup_conversion.result`, `sync-verification.signup_conversion[.result]` (`server/api/auth/verify.get.ts:58-66,89-102,157-166`; `server/api/auth/sync-verification.post.ts:116-129,163-172`).
- CSP reports: `POST /api/security/csp-report` normalizes up to 20 reports per request (16 KB cap), strips query strings and fragments, and writes `console.warn('[csp-report]', ...)`. No table (`server/api/security/csp-report.post.ts:1-80`); wired via `report-uri`/`report-to` in `server/utils/securityHeaders.ts:128-129`.
- MCP: `recordMcpSecurityEvent` logs `[mcp/security]` and, unless `persist: false`, inserts into `public.mcp_tool_audit_log` through `recordToolAudit` (`server/mcp/securityLog.ts:12-24,83-104`; `server/mcp/authorization.ts:135-143`; table in `supabase/migrations/20260602232534_mcp_marketing_tools.sql:53`). Event kinds: `auth_missing`, `auth_invalid`, `auth_expired`, `auth_email_unverified`, `session_mismatch`, `session_unknown`, `rate_limit_http`, `rate_limit_tool`, `subscription_required`, `access_denied`, `tool_execution_failed`, `reviewer_sample_provisioned`.
- Guest scan activity: the public guest page posts `{ guest }` or `{ query }` to `/api/public/events/{token}/lookup` (`app/pages/r/[token].vue:323-335,408`), which calls RPC `record_guest_lookup` into `public.guest_lookup_activity` (count and timestamps per guest or missed name; no IP, device or cookie) (`server/api/public/events/[token]/lookup.post.ts:1-42`; `supabase/migrations/20261123120000_guest_lookup_activity.sql:22-32,74-77`).
- AI floor plan attempts: every attempt is inserted into `public.floorplan_import_attempts` with `outcome` in `ok, no_entitlement, pass_cap, rate_limited, bad_file, too_large, extraction_failed` (`server/api/events/[eventId]/floorplan/ai-import.post.ts:60-68`; `supabase/migrations/20260902120000_floorplan_import_attempts.sql:14-35`).
- Onboarding tour state: `public.user_onboarding.tour_completed_at` / `tour_skipped_at` (`app/components/onboarding/SampleEventTour.vue:106-129,335,343`; `supabase/migrations/20260704130000_user_onboarding.sql:10-14`).
- Email telemetry: `email_events` and `email_delivery` (Section 6).
- Not present: Meta pixel (`fbq`), Plausible, `@vercel/analytics`, Speed Insights, `navigator.sendBeacon`, a GTM container. Searched the whole snapshot; the only `plausible` hits are the English word in import code.

### 5h. What an iOS client should mirror

Derived strictly from the above.

1. Same PostHog project, with `distinct_id` = Supabase `auth.users.id`, so web and iOS merge into one person. Call identify on sign-in and session restore with `$set` `{ email, name }`; call the SDK reset on sign-out. Web `$set_once` keys are `first_seen_at`, `first_landing_path`, `first_referrer`, `first_gclid`, `first_utm_source`, `first_utm_medium`, `first_utm_campaign`.
2. Honor the same consent model: web is opt-out by default until accepted, and the account-level flag is `users.analytics_consent` / `analytics_consent_at`. That flag also gates the server-side trigger events and Enhanced Conversions.
3. No session replay on iOS (the published privacy policy says so).
4. Do not emit `real_event_created` or `sample_event_provisioned` from the app. The database trigger already sends them for any insert into `events` when `users.analytics_consent` is true.
5. Reuse these exact names and properties where the iOS feature exists:
   - Signup: `sign_up_started {method}`, `sign_up_failed {reason}`, `signup_completed`, `sign_up {transaction_id: user id}`.
   - Onboarding and sample: `sample_event_viewed {event_id}`, `onboarding_tour_completed`, `onboarding_tour_skipped {step}`, `sample_cleared {surface, tables, guests}`.
   - Events and seating: `event_created {event_id}`, `auto_seat_applied {event_id, seated, unplaced, sample}`, `auto_seat_undone {event_id, guests}`, `undo_blocked {reason}`, `save_failed {surface}`, `create_gate_failed`.
   - Guest import: `guest_import_failed {stage, reason}`, `guest_import_over_cap {event_id, kept, over}`.
   - AI floor plan: `floorplan_ai_analyzed {event_id, tables_detected, fixtures_detected, confidence, cached, scale_source, source_kind, upload_kind, upload_bytes, pdf_pages}`, `floorplan_ai_applied {event_id, mode, tables, shapes}`.
   - QR and sharing: `qr_readiness_shown {event_id, ready, unseated, issues}`, `qr_guest_preview_opened {event_id}`, `qr_readiness_auto_seat_clicked {event_id, unseated}`, `qr_tablemates_toggled {event_id, enabled}`, `qr_sign_opened {event_id}`, `qr_sign_downloaded {event_id, size, template, accent}`.
   - Purchase funnel: `pass_checkout_started {tier, event_id}`, `begin_checkout {plan, plan_label}`, `purchase {transaction_id, plan, plan_label}`, `pass_purchase_completed {tier}`, `pass_purchase_return {state}`.
6. Web-only by nature (no iOS equivalent implied): `sample_app_cta_clicked`, `sample_import_*`, `qr_sign_canva_clicked`, `mobile_event_action`, `canvas_zoom_hint_shown`, and the public guest page events `guest_lookup_submitted`, `guest_lookup_error`, `guest_map_shown`.
7. The GA4 Measurement Protocol events and `conversion_log` rows are produced only inside Nuxt endpoints (`/api/events`, `/api/import/commit`, `/api/events/invite`, `/api/auth/verify`, `/api/auth/sync-verification`, the Stripe webhook). Any iOS flow that writes to Supabase directly, uses an Edge Function, or pays through StoreKit produces none of them.
8. The web sets no plan or tier person property and registers no super properties, so there is nothing to mirror there.

## 6. Emails and notifications

There are two independent email systems, both on Resend:

- **Nuxt server path (used by the website).** `server/emails/sendEmail.ts` (raw `fetch` to `https://api.resend.com/emails`, `:34-47`) and `server/utils/email.ts` (Resend SDK, `:51-57`). The web client calls only Nuxt endpoints: `/api/auth/send-verification` (`app/composables/useAuth.ts:128`, `app/pages/auth/verified.vue:123`, `app/pages/auth/pending-verification.vue:221`), `/api/auth/request-password-reset` (`app/pages/auth/forgot-password.vue:111,142`), `/api/events/invite` (`app/components/events/ShareManager.vue:335`). No `functions.invoke` exists in `app/` or `server/`.
- **Supabase Edge Function path (labelled for iOS).** `supabase/migrations/20260621120000_ios_email_delivery_system.sql:1-7`: "backs the native iOS email flows, which run entirely on Supabase Edge Functions (the iOS app never calls Resend or the Nuxt APIs)" and "does NOT touch the existing Nuxt email system". All sends go through `supabase/functions/_shared/resend.ts:45-91` with a fixed template registry (`_shared/email/render.ts:15-23`).

Sender and reply-to:

| Path | From | Reply-To |
|---|---|---|
| Nuxt `sendEmail` | `INVITE_FROM_EMAIL` (`nuxt.config.ts:291`, `.env.example:77-78`); fallback `A Seat Awaits <onboarding@resend.dev>` (`server/emails/sendEmail.ts:28`) | none set |
| Nuxt `sendInviteEmail` | `INVITE_FROM_EMAIL`; fallback `no-reply@aseatawaits.com` (`server/utils/email.ts:34`) | none set |
| Edge | `RESEND_FROM_EMAIL`, example `A Seat Awaits <no-reply@aseatawaits.com>`; fails closed and rejects `onboarding@resend.dev` (`supabase/functions/_shared/env.ts:54-64`, `.env.example:14`) | `RESEND_REPLY_TO_EMAIL`, example `support@aseatawaits.com` (`_shared/resend.ts:67`, `.env.example:16`) |

### 6a. Every email the system can send

| # | Email | Path | Trigger | Subject (quoted) | Body, CTA and link target | Limits and tracking |
|---|---|---|---|---|---|---|
| 1 | Verify email | Nuxt (web) | Signup, and "resend" on pending/verified pages -> `POST /api/auth/send-verification` (`server/api/auth/send-verification.post.ts:80-89`) | "Confirm your A Seat Awaits account" | Heading "Verify your email address"; "Thanks for signing up for A Seat Awaits. Please verify your email address to get started."; CTA "Verify Email" -> Supabase `magiclink` action link redirecting to `{site}/auth/verified[?redirect=]` (`server/services/auth/generateVerificationLink.ts:15-27`; `server/emails/templates/verifyEmail.ts:65,79,117-133`) | 1 per 60 s per email, 5 per hour per IP, Nitro storage (`send-verification.post.ts:20-23,45-67`); UI cooldown 60 s (`pending-verification.vue:229`) |
| 2 | Verify email | Edge (iOS) | `send-verification-email`, public | "Confirm your A Seat Awaits account" | Heading "Confirm your email address"; CTA "Verify Email"; "This link expires in 24 hours."; `magiclink` redirecting to `{PUBLIC_SITE_URL}/auth/confirm` (`supabase/functions/send-verification-email/index.ts:59-82`; `_shared/email/templates/verifyEmail.ts:23-36`) | 3 per 15 min per email, 10 per 15 min per IP (`index.ts:43-46`); idempotency key `verify-email/{email}/{minute}`; tag `category=verify_email`; `email_delivery` row; generic response; suppression check (`:49-53`) |
| 3 | Password reset | Nuxt (web) | `POST /api/auth/request-password-reset` (`server/api/auth/request-password-reset.post.ts:69-78`) | "Reset your A Seat Awaits password" | Heading "Reset your password"; CTA "Reset Password" -> Supabase `recovery` link redirecting to `{site}/auth/reset-password` (`:45-53`); "This link expires in 1 hour." (`server/emails/templates/resetPassword.ts:72,86,99,134-152`) | 1 per 60 s per email (silently returns `sent: true`), 5 per hour per IP (`:7-10,21-38`); always generic response |
| 4 | Password reset | Edge (iOS) | `send-password-reset-email`, public | "Reset your password — A Seat Awaits" | Same intent; CTA "Reset Password" -> `recovery` link redirecting to `{PUBLIC_SITE_URL}/auth/reset-password`; "This link expires in 1 hour." (`supabase/functions/send-password-reset-email/index.ts:45-69`; `_shared/email/templates/resetPassword.ts:19-42`) | 3 per 15 min per email, 10 per 15 min per IP (`:37-40`); key `password-reset/{email}/{minute}`; tag `category=password_reset`; `email_delivery` row |
| 5 | Collaborator invitation | Nuxt (web) | Owner invites in ShareManager -> `POST /api/events/invite` (`server/api/events/invite.post.ts:74-119`) | "You're invited to collaborate on {eventName} · A Seat Awaits" (`server/utils/email.ts:54`) | "{inviter} has invited you to collaborate on the event "{eventName}" in A Seat Awaits."; fixed access list (manage guest list and seating, edit table layouts, collaborate), not role-aware; CTA "Open event" -> `{site}/invite/{token}` (`invite.post.ts:72`; `server/emails/eventManageInviteTemplate.ts:115,151-182`) | Cap enforced by RPC `create_event_invitation_enforced`; on send failure the invitation is revoked and a 500 returned (`invite.post.ts:120-129`); no per-user rate limit in this handler |
| 6 | Collaborator invitation | Edge (iOS) | `send-event-invitation` (JWT), body `{eventId, inviteeName, inviteeEmail, role}` | Same string, sanitized to 140 chars | Role badge and role-aware access list (Viewer: view guest list, seating, floor plan; Editor: manage, assign, edit, collaborate); optional Date/Location; CTA "Open Invitation" -> `{PUBLIC_SITE_URL}/invite/{token}` (`_shared/email/templates/eventInvitation.ts:27-38,80,95`; `_shared/invitationDelivery.ts:21-23`) | 20 creates per hour per inviter (`send-event-invitation/index.ts:52-60`); key `event-invite/{id}/{attempt}`; tags `category=event_invitation`, `role`; updates `event_invitations.resend_email_id/email_status/email_send_attempts/email_last_sent_at/email_last_error` and inserts `email_delivery`; failed sends keep the invitation with `email_status='failed'` (`invitationDelivery.ts:71-102`) |
| 7 | Invitation resend | Edge (iOS) | `resend-event-invitation` (JWT), body `{invitationId}` | Same as 6 | Same template, same token (no rotation) | 60 s per-invitation cooldown and 30 per hour per owner (`resend-event-invitation/index.ts:25,57-73`). The web has no dedicated resend endpoint |
| 8 | Welcome / onboarding | Nuxt (web) | `handleOnboardingEmail` (`server/emails/onboardingController.ts:16-162`) from: email verification (`server/api/auth/verify.get.ts:48-52`, `sync-verification.post.ts:95-99`), every sign-in via `app/plugins/onboarding.client.ts:6-19` -> `POST /api/onboarding/check` (`:55-58,81`, skipped until `email_verified_at`), and the Stripe webhook when a subscription becomes `active`/`trialing` (`server/api/stripe/webhook.post.ts:279-297`) | Per tier, see 6b | Per tier, see 6b | Sent once per tier via `onboarding_status.<tier>_sent` (`supabase/migrations/20251207000000_onboarding_status.sql:1-8`; `core_sent` added in `20260530000000_add_core_tier.sql:15`) |
| 9 | Trial ending | Nuxt (web) | Stripe `customer.subscription.trial_will_end` (`server/api/stripe/webhook.post.ts:644-710,734-748`); awaited so a failure makes Stripe retry | "Your {PlanName} trial ends in 3 days" | "On {chargeDate}, we'll charge {amount} for your first {month/year} of {plan}."; CTA "Manage subscription" -> `{site}/account/billing` (`server/emails/templates/trialEnding.ts:11-27,88,119-123`) | Timing is Stripe's; no app-side limit |
| 10 | Release announcement (promo) | Nuxt, dev only | `POST /api/emails/send-release`, returns 404 when `NODE_ENV === 'production'` (`server/api/emails/send-release.post.ts:1-35`) | "A Seat Awaits is Live! Here's an exclusive offer for you" | "Hey {name}, the wait is over!"; promo code block; CTA "Get Started Free" -> `{site}` (`server/emails/templates/releaseAnnouncement.ts:10-35,119,159-163`) | Manual one-off; no list, no unsubscribe |
| 11 | Onboarding test send | Nuxt, dev or service key | `GET /api/onboarding/test?user=&tier=` (`server/api/onboarding/test.get.ts`) | "[TEST] {tier subject}" | Same templates as 8 | Not user-facing |

Registered in the Edge template registry but with NO caller (searched `templateKey` and `sendTemplatedEmail(` under `supabase/functions/`: only verify-email, password-reset, event-invitation are used):

| Template key | Subject | CTA |
|---|---|---|
| `welcome` | free "Welcome to A Seat Awaits! Let's get started." / core "Welcome to Core! Let's plan your event." / essentials "Welcome to Essentials! Unlock your event potential." / signature "Welcome to Signature! Collaborative planning awaits." / elite "Welcome to Elite! The best of A Seat Awaits." (`_shared/email/templates/welcome.ts:16-22`) | "Get Started" -> `{site}/events`; features from `_shared/email/plans.ts:15-69` |
| `trial-ending` | "Your A Seat Awaits trial ends soon" (`templates/trialEnding.ts:28`) | "Manage subscription" |
| `payment-issue` | "Action needed: update your payment method" (`templates/paymentIssue.ts:35`) | "Update Payment Method"; vetted issue strings only (`:19-25`) |
| `subscription-changed` | "Your subscription is active" / "Your plan was upgraded" / "Your plan was changed" / "Your plan change is scheduled" / "Your subscription will end" / "Your subscription was resumed" / "Your subscription was canceled" (`templates/subscriptionChanged.ts:26-44`) | "Manage subscription" |

Emails that do NOT exist in app code: purchase receipt or Event Pass confirmation, payment failed, subscription canceled, refund, account deleted, password changed, invitation accepted, event reminders. The Stripe webhook handles `invoice.payment_failed`, `customer.subscription.deleted` and `charge.refunded` with database updates only (`server/api/stripe/webhook.post.ts:716-790`); the only senders in `server/` (`sendEmail(` and `sendInviteEmail(`) are rows 1, 3, 5, 8, 9, 10 and 11 above. `server/api/account/delete.post.ts` sends nothing.

### 6b. Plan-specific onboarding variants (Nuxt)

`server/emails/onboardingController.ts:64-105`, templates in `server/emails/templates/onboarding/`:

| Tier | Subject | Key copy | CTA -> target |
|---|---|---|---|
| free | "Welcome to A Seat Awaits! Let's get started." | Explore the sample wedding; "Passes start at $9.99, paid once per event, with no subscription."; share the guest QR code (`free.ts:7-28`) | "Open the sample wedding" -> `/events/sample`; secondary link -> `/subscription` (`free.ts:145-160`) |
| core | "Welcome to Core! Your 14-day free trial has started." | 1 event, 50 guests; "We'll email you 3 days before it ends" (`core.ts:7-27`) | "Go to Dashboard" -> `/events` |
| essentials | "Welcome to Essentials! Unlock your event potential." | 3 events, 150 guests, AI import, export and print (`essentials.ts:7-27`) | "Go to Dashboard" -> `/events` |
| signature | "Welcome to Signature! Collaborative planning awaits." | 2 collaborators per event, 10 events, 500 guests (`signature.ts:7-25`) | "Start Collaborating" -> `/events` |
| elite | "Welcome to Elite! Experience the best of A Seat Awaits." | 100 events, 1,000 guests, 5 collaborators (`elite.ts:7-25`) | "Access Your Account" -> `/events` |

Tier mapping from `users.subscription_tier`: `basic` -> essentials, `pro` -> signature, `elite` -> elite, `core` -> core in `/api/onboarding/check` and the webhook (`server/api/onboarding/check.post.ts:69-75`; `webhook.post.ts:282-288`). The two verification handlers have no `core` entry and fall back to `free` (`verify.get.ts:41-47`; `sync-verification.post.ts:88-94`). There is no Event Pass variant; a pass buyer receives only the free welcome.

### 6c. Delivery tracking, suppression, unsubscribe

- Nuxt webhook: `POST /api/resend/webhook` verifies `svix-signature` against `RESEND_WEBHOOK_SECRET` and inserts one `email_events` row per recipient: `email_id`, `event_type` (`email.sent|delivered|delivery_delayed|bounced|complained|opened|clicked`), `from_address`, `to_address`, `subject`, bounce fields, `raw_payload`, `event_timestamp` (`server/api/resend/webhook.post.ts:10-17,91-137`; `supabase/migrations/20260128100000_email_events.sql:4-28`). SQL helpers `is_email_bounced()` and `get_email_stats()` exist (`:57-80`) but nothing in `server/` calls them, so the Nuxt path does not suppress sends to bounced addresses.
- Edge webhook: `resend-webhook` verifies the Svix signature over the raw body, inserts into `email_delivery` (idempotent on unique `svix_event_id`), updates `event_invitations.email_status` (`sent|delivered|delayed|bounced|complained`), and upserts `email_suppressions` on a complaint or permanent bounce (`supabase/functions/resend-webhook/index.ts:18-27,51-115`). Owners read status through RPC `invitation_delivery_status(p_event_id)` (`20260621120000_ios_email_delivery_system.sql:225-247`). Rate limits are persistent via `consume_rate_limit()` in `public.email_rate_limits` and fail closed (`_shared/rateLimit.ts:23-49`).
- Unsubscribe: none. No `unsubscribe` or `List-Unsubscribe` string exists in `server/emails/`, `server/utils/email.ts` or `supabase/functions/`. All production emails are transactional. Footers carry only a copyright line and optional links (Nuxt `server/emails/emailTheme.ts:241-251`; Edge footer links Support `/help`, Privacy `/privacy`, Terms `/terms`, `_shared/email/layout.ts:24-30`).
- `public/email/chatgpt-launch-hero.jpg` and `chatgpt-launch-proof.gif` exist but no code references them.

Gaps worth noting for the iOS path: `{site}/auth/confirm` (the Edge verification redirect) has no matching page in `app/pages/auth/` (`forgot-password`, `pending-verification`, `reset-password`, `verified` only) and appears nowhere else in the snapshot. The Edge path sends no welcome email, so an account created and verified purely through iOS gets one only if it later signs in on the web (the onboarding plugin) or a Stripe subscription activates.

### 6d. In-app notifications, push, SMS, scheduled jobs

- In-app: a transient toast system, `useToast()` with types `success|error|info|warning` and auto-dismiss of 4 s / 6 s / 4 s / 5 s (`app/composables/useToast.ts:1-52`), rendered by `app/components/ui/AppToast.vue`. Notable toasts: "Subscription activated! Welcome aboard." and "Payment received! Thank you." (`app/pages/subscription.vue:752,755`); "Could not verify your payment yet. Please refresh to try again." (`:726`); "That change could not be saved. Check your connection and try again." (`app/components/events/EventWorkspace.vue:2585`); "We could not load everything for this event. Your data is safe..." (`:1409`); undo-skipped notice (`:2366`); "Your chart from the sample app came with you." (`app/pages/events/new.vue:173`). Modal confirms use `useAlert` / `AppAlertDialog`. Other in-app surfaces: the cookie banner, the sample event banner and tour, and a timed sample-event reminder dialog after 5 minutes (`app/composables/useSampleEventReminder.ts:10-11`). There is no notification center, inbox, or unread badge.
- Push notifications: none. Searched `app/`, `server/`, `shared/`, `supabase/functions/`, `public/`, `package.json` for `apns`, `web-push`, `pushManager`, `serviceWorker`, `firebase`, `fcm`, `onesignal`, `Notification.requestPermission`: no matches.
- SMS: none. Searched `twilio`, `sms`, `vonage`: no matches.
- Scheduled / cron jobs: none in the application. `nuxt.config.ts` has no scheduled tasks, there is no `vercel.json`, and no `server/tasks/` directory. The only schedules are CI: `.github/workflows/security.yml:8-10` (`cron: '0 9 * * 1'`, security scans) and weekly Dependabot (`.github/dependabot.yml`). Two SQL maintenance functions are documented as "run from a scheduled job" but no schedule is created: rate-limit cleanup with a commented-out `cron.schedule` (`supabase/migrations/20260127000000_auth_rate_limiting.sql:60,84-87`) and `purge_email_delivery_payloads()` (30-day payload / 180-day row retention, `20260621120000_ios_email_delivery_system.sql:78-95`). The trial-ending email is timed by Stripe's webhook, not by a cron.


---

## 7. The ChatGPT app / MCP server

Sources: `server/mcp/README.md`, `server/mcp/*.ts`, `shared/mcp/*.ts`, `server/api/mcp/*`, `server/routes/.well-known/*`, `review/README.md`, `review/manifest.json`, `chatgpt-app-submission.json`, `app/pages/oauth/consent.vue`, migrations `20260602232534_mcp_marketing_tools.sql` and `20260822100000_mcp_atomic_entitlements.sql`.

### 7.1 What it is

- App name "A Seat Awaits", slug `a-seat-awaits`, version `1.1.0`, categories Business / Events / Productivity, support `support@aseatawaits.com` (`shared/mcp/appMetadata.ts:8-36`).
- Tagline: "Plan events and seating with your A Seat Awaits account, right in ChatGPT." (`shared/mcp/appMetadata.ts:11`).
- Endpoint `POST/GET/DELETE /api/mcp` (Streamable HTTP, stateful sessions; `server/api/mcp/index.{post,get,delete}.ts`, `server/mcp/httpHandler.ts`). `GET` (SSE) is declined with 405 on serverless; sessions are persisted to Upstash Redis when configured (`server/mcp/README.md:24-36,92-97`). Session TTL 86,400 s; tool timeout 25 s; SSE stream max 240 s (`server/mcp/config.ts:24-44`).
- Discovery: `/.well-known/mcp-app.json`, `/.well-known/oauth-protected-resource` (RFC 9728; authorization server is the Supabase project's `/auth/v1`, scopes `openid email profile`; `server/mcp/protectedResource.ts:44-57`), `/.well-known/openai-apps-challenge` (`server/routes/.well-known/`).
- A separate, older, unauthenticated "plugin" surface also exists for agents: `public/.well-known/ai-plugin.json` + `public/openapi.json`, exposing only the public QR lookup endpoints.
- v1.1.0 removed the marketing/analytics tools; planner tools only (`review/README.md:8-14`). Leftovers from v1.0 remain in the tree: `server/services/marketing/*`, `shared/marketing/*`, `mcpMonthSchema`/`mcpRangeDaysSchema`/`mcpAttributionSourceSchema` in `server/mcp/schemas.ts:3-37`, and table `mcp_access_invites` (unused in code).

### 7.2 Authentication and authorization

- Credentials accepted (`server/mcp/README.md:40-50`, `server/mcp/auth.ts`): (1) MCP API token `Authorization: Bearer mcp_<prefix>_<secret>` (hashed in `mcp_api_keys`; no web UI issues these, the table is only referenced in `server/mcp/auth.ts`); (2) Supabase OAuth JWT that carries the OAuth-only `client_id` claim (the path ChatGPT uses; an ordinary app session JWT without `client_id` is not accepted on this path); (3) same-origin Supabase cookie session.
- Email verification required (403 otherwise). OAuth consent screen is `app/pages/oauth/consent.vue`, with scope labels from `shared/mcp/scopeLabels.ts:3-7` and the data-access summary at `shared/mcp/scopeLabels.ts:14-18`. Consent triggers `POST /api/mcp/sync-access`.
- Tool visibility is per user in `mcp_tool_access`, synced from effective access on initialize, on consent, and after billing changes via `scheduleMcpTierSync` (`server/mcp/syncHooks.ts`; called from the Stripe webhook, `sync`, `change-plan`). There is no hook for Apple-origin purchases in this repo; such a user's grants would refresh on the next MCP initialize.
- Effective rank = max(subscription plan, pass equivalent). Pass mapping `starter -> core`, `standard -> basic`, `premium -> pro` (`shared/mcp/tierTools.ts:24-28`). No pass and no active subscription = MCP blocked, unless the user collaborates on an entitled shared event (bootstrap tools only: `planner_list_events`, `planner_get_account_limits`, `planner_get_event_passes`; `shared/mcp/tierTools.ts:151-155`).
- Event-scoped tools take the target event's entitlement (owner subscription merged with the attached pass), so a free editor can work on a paid shared event (`server/mcp/eventEntitlement.ts`, `server/mcp/README.md:73-78`).
- Staff: `MCP_REVIEWER_EMAILS` (elite rank, isolated auto-provisioned "Sample Wedding Reception", only sample-marked events visible) and `MCP_OPERATOR_EMAILS` + `LEGAL_SUPPORT_EMAIL` (full access) (`server/mcp/config.ts:10-22`, `server/mcp/reviewerContext.ts`).

### 7.3 Tools (30)

Names and minimum rank from `shared/mcp/tierTools.ts:39-115`; descriptions in `server/mcp/plannerCatalog.ts`, handlers in `server/mcp/plannerTools.ts`, queries in `plannerQueries.ts` / `plannerActionQueries.ts` / `plannerInsightQueries.ts`.

| Min rank | Included with | Tools |
|---|---|---|
| `core` (17) | any Event Pass, Pro, legacy Core+ | `planner_list_events`, `planner_get_account_limits`, `planner_get_event_passes`, `planner_create_event` (W), `planner_get_event`, `planner_search_guests`, `planner_list_guests`, `planner_list_unassigned_guests`, `planner_get_guest_assignment`, `planner_get_table_guests`, `planner_get_seating_context`, `planner_create_table` (W), `planner_update_table` (W), `planner_assign_guest_to_table` (W), `planner_unassign_guest` (W), `planner_apply_seating_plan` (W), `planner_list_table_assignments` |
| `basic` (+3 = 20) | Standard/Premium Pass, Pro, legacy Essentials+ | `planner_import_guests` (W), `planner_get_event_stats`, `planner_get_event_summary` |
| `pro` (+7 = 27) | Premium Pass, Pro, legacy Signature | `planner_get_seating_overview`, `planner_get_collaboration_summary`, `planner_find_duplicate_guests`, `planner_get_capacity_warnings`, `planner_get_public_lookup_status`, `planner_run_event_health_check`, `planner_answer_event_question` |
| `elite` (+3 = 30) | Pro subscription | `planner_get_multi_event_dashboard`, `planner_get_events_needing_attention`, `planner_recommend_next_actions` |

- (W) = the seven write tools (`PLANNER_MUTATING_TOOLS`, `shared/mcp/tierTools.ts:118-126`); each is `destructiveHint: true` and requires `user_confirmed: true` (`server/mcp/README.md:101-106`).
- Input limits (`server/mcp/schemas.ts`): event name 1-200 chars; table name 1-120; table capacity 1-100 (default 10); batch table create max 30; seating plan max 500 lines; guest name 1-200; `names` array max 1000; `guest_list` text max 100,000 chars; `planner_answer_event_question` takes an enum `question_type` of `unassigned_guests`, `tables_with_room`, `over_capacity_tables`, `assigned_guest_count`, `event_completion_status`, `closest_event_to_completion`.
- Writes go through service-role SQL functions so entitlement and caps are atomic: `mcp_create_event`, `mcp_import_guest_names`, `mcp_event_guest_counts`, `mcp_apply_seating_assignments`, `mcp_update_event_table` (migration `20260822100000`; call sites `server/mcp/plannerActionQueries.ts`, `plannerQueries.ts`).
- Seating is table-level only here too: assignments are `{guest_name, table_name|null}`; there is no seat/chair concept in any tool.
- New tables get a floor-plan position automatically (`server/mcp/floorplanPlacement.ts`, reusing `shared/floorplan/smartPlacement.ts`).
- Inline widget: `planner_get_seating_overview` and `planner_apply_seating_plan` render `ui://widget/seating-overview.html`, a self-contained per-table occupancy card (`server/mcp/widgets/seatingOverviewWidget.ts`).
- Explicitly not supported in ChatGPT (`shared/mcp/appMetadata.ts:29-35`): floor plan editing, deleting events or guests, purchases/billing, the website's AI spreadsheet import.
- Response envelope `{ status, tool, data | error }`; access-denied text is factual and points to the website: "This feature is not included with your current A Seat Awaits access. It is available with {X}. You can review or change your plan on aseatawaits.com." (`shared/mcp/subscriptionUpgrade.ts:27-33`).
- Dead link: `MCP_MANAGE_PLAN_URL = 'https://aseatawaits.com/pricing'` (`shared/mcp/subscriptionUpgrade.ts:13`, also `server/mcp/plannerQueries.ts:616`), but there is no `/pricing` page or redirect in `app/pages` or `nuxt.config.ts`; the pricing page is `/subscription`.

### 7.4 What usage is tracked

There is no dedicated "ChatGPT usage" counter, quota table, or PostHog event for MCP. What exists:

| Store | What is recorded | Where |
|---|---|---|
| `mcp_tool_audit_log` | One row per audited call or security event: `user_id`, `api_key_id`, `tool_name`, `success`, `error_code`, `metadata` jsonb, `created_at` | `server/mcp/authorization.ts:135-151` (`recordToolAudit`) |
| Security events (also into the audit log unless `persist: false`) | Kinds: `auth_missing`, `auth_invalid`, `auth_expired`, `auth_email_unverified`, `session_mismatch`, `session_unknown`, `rate_limit_http`, `rate_limit_tool`, `subscription_required`, `access_denied`, `tool_execution_failed`, `reviewer_sample_provisioned`; logged as `[mcp/security]` JSON with correlation id, user id, tool, IP | `server/mcp/securityLog.ts:13-104` |
| `mcp_tool_change_events` | Immutable grant/revoke/catalog change rows (`change_type` enum `tool_added`, `tool_updated`, `tool_disabled`, `tool_enabled`, `tool_removed`, `access_granted`, `access_revoked`) with before/after state | `server/mcp/changeLog.ts:38-56` |
| `mcp_tool_access` | Current per-user tool grants | `server/mcp/access.ts`, `provisioning.ts` |
| `mcp_api_keys.last_used_at` | Last use of an API token | `server/mcp/auth.ts` |
| Rate limits (Redis or in-memory) | HTTP 90/min per IP, 45/min per user, 30 auth failures/min per IP (`server/mcp/rateLimit.ts:28-32`); tools per user per hour: read 300, write 50, analytics 100 (`shared/mcp/toolRateLimits.ts:10-14`) | |

Events created through MCP are ordinary `events` rows, so the DB trigger that posts `real_event_created` to PostHog (section 5) fires for them as well, subject to `users.analytics_consent`.

---

## 8. Design language

### 8.1 Tokens and where they live

- `tailwind.config.ts` is essentially empty: `darkMode: 'class'`, content globs, `theme.extend: {}`, no plugins (lines 3-24). Tailwind 4 via `@tailwindcss/vite`.
- `app/assets/css/main.css:4-7` defines the only theme tokens: `--color-primary: #4f46e5` (indigo) and `--color-primary-foreground: #ffffff`. This token is not the brand color in practice; the brand purple is applied as arbitrary-value utilities throughout.
- Page backgrounds: light `#f9fafb`, dark `#020617` (`app/assets/css/main.css:9-17`).
- There is no spacing, radius, or typography token file. The system is "Tailwind defaults + hard-coded brand hexes". `.cursor/rules/020-ui-ux-tailwind.mdc` asks for `Base*` components and configured `primary/secondary/danger` colors, but the code uses `App*` components and literal hexes, so that rule is stale.

### 8.2 Brand colors (measured by usage count under `app/`)

| Hex | Uses | Role |
|---|---|---|
| `#43204f` | 579 | Brand purple. Primary buttons, links, rings, borders in light mode; PWA `theme_color` and `background_color` (`public/site.webmanifest`) |
| `#cda8e6` | 418 | Lavender. The brand accent in dark mode (text, rings, borders, drag-over state) |
| `#6a3180` | 69 | Primary button fill in dark mode |
| `#371a40` | 59 | Primary hover (light) |
| `#7a3994` | 52 | Primary hover (dark) |
| `#e0bfef`, `#e6d0f3`, `#1b0b21`, `#1e0a24`, `#14081a` | few | Light lavender tints and near-black purple gradient stops on marketing sections |

- Neutrals are Tailwind `slate` (dominant) with some `gray`: text `slate-900/700/600/500/400`, surfaces `slate-50/100` (light) and `slate-900/800/950` (dark).
- Semantic: danger `red-600` (dark `red-400`, `red-900` surfaces); success `#22c55e` / `rgb(34,197,94)` (drop-success animation, `main.css:201-269`); error `rgb(239,68,68)` (drop-error shake, `main.css:118-190`); badges use Tailwind blue/green/yellow-amber/red/slate/cyan (`app/components/ui/AppBadge.vue:14-21`).
- Group palette (guest groups): `shared/constants/groupColors.ts`; sample groups use `#8b5cf6`, `#ec4899`, `#3b82f6`, `#10b981`, `#f59e0b` (section 2A.11).
- Floor plan canvas has its own palette object (`app/floorplan/theme.ts`): separate light and dark themes for 2D (dark is a "blueprint" look: deep navy background, thin white walls, white-filled tables) and 3D (see section 2B.12).
- Email palette (`server/emails/emailTheme.ts:7-37`, mirrored in `supabase/functions/_shared/email/theme.ts`): brandPurple `#43204f`, brandPurpleDark `#371a40`, brandPurpleLight `#6b3a7d`, bg `#f8f9fc` / dark `#0f0f1a`, card `#ffffff` / `#1c1c2e`, text `#1e293b` / `#e2e8f0`, muted `#64748b` / `#94a3b8`, accents emerald `#059669`, violet `#7c3aed`, amber `#d97706`, pink `#db2777`.

### 8.3 Typography

- No web font is loaded for the app UI: no font link in `nuxt.config.ts` head, no `@font-face` in `main.css`, no `font-family` in components beyond SVG fallbacks. The UI renders in Tailwind's default system stack (`ui-sans-serif, system-ui, ...`). `font-sans` appears 4 times, `font-mono` 6 times; no serif or display class in the app shell.
- Emails use `-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif` (`server/emails/emailTheme.ts:67`).
- The only bundled fonts are for the QR welcome sign, served from `public/fonts/sign/` and `server/assets/fonts/`: Playfair Display 600 (`display.woff`), Cormorant Garamond 500 + italic (`serif.woff`, `serif-italic.woff`), Great Vibes 400 (`script.woff`), Montserrat 500/700 (`sans.woff`, `sans-bold.woff`), all SIL OFL (`server/assets/fonts/README.md`).

### 8.4 Shape, elevation, components, motion

- Radius usage counts: `rounded-lg` 292, `rounded-full` 226, `rounded-xl` 116, `rounded` 74, `rounded-2xl` 72, `rounded-md` 37, `rounded-3xl` 13. Buttons are `rounded-lg`, cards `rounded-xl`, badges and avatars `rounded-full`, marketing panels `rounded-2xl`/`3xl`.
- Elevation: `shadow-sm` 137 (default card), `shadow-lg` 41, `shadow-xl` 39, `shadow-2xl` 20.
- Primitives under `app/components/ui/`: `AppButton` (variants `primary | secondary | outline | ghost | danger`; sizes `sm px-3 py-1.5 text-sm`, `md px-4 py-2.5 text-sm`, `lg px-6 py-3 text-base`, `xl px-8 py-4 text-lg`; `font-medium rounded-lg`, focus ring `ring-2 ring-offset-2`; `AppButton.vue:19-35`), `AppCard` (`bg-white dark:bg-slate-900/60 rounded-xl border border-slate-200 dark:border-slate-700/60 shadow-sm`, padding `p-6`), `AppBadge`, `AppInput`, `AppSelect`, `AppSwitch`, `AppModal`, `AppAlertDialog`, `AppToast`, `AppTooltip`, `ThemeToggle`, `CookieConsentBanner`, `LoadingAnimation`, `ScrollReveal`, `SectionHeading`, `DemoVideo`, `VideoCard`, `AntigravityBackground`.
- Icons: `lucide-vue-next`; emoji picker `emoji-mart-vue-fast` (used for decor shape emoji) (`package.json`).
- Motion: drag-over pulse in brand purple, drop-success pop + green glow + check mark, drop-error shake + red glow, each 400-800 ms, with dark variants (`app/assets/css/main.css:19-330`); marketing scroll reveals (`app/directives/reveal.ts`, `app/composables/usePremiumMotion.ts`, `app/utils/scrollMotion.ts`).

### 8.5 Dark mode

- Fully supported in the app shell via Tailwind `dark:` classes on `<html class="dark">`. `@nuxtjs/color-mode` config: `preference: 'system'`, `fallback: 'light'`, `classSuffix: ''`, storage key `ysa_color_mode` (`nuxt.config.ts:95-100`). `ThemeToggle.vue` flips light/dark (sun/moon icons) and lives only in the signed-in `MainHeader`; marketing pages have no toggle (section 1.3).
- A second, older theme composable `app/composables/useTheme.ts` (storage key `ysa_theme`, `light | dark | system`) is still in the tree alongside color-mode.
- Emails declare `color-scheme: light dark` and ship dark overrides (`server/emails/emailTheme.ts:44-60`).
- The floor plan canvas has its own dark "blueprint" theme, separate from the page chrome (section 2B.12).

### 8.6 Logo and brand assets

- `public/brand/main-logo.svg`, `public/brand/hero-logo.svg` (identical bytes, 122,062), `public/brand/icon-favicon.svg` (74,271); originals in `Main_Icons/` (`Main_Logo.svg`, `Icon_Favicon.svg`, `1.svg`, `2.svg`, `4.png`).
- Favicons/PWA: `public/favicon.svg`, `favicon.ico`, `favicon-96x96.png`, `apple-touch-icon.png` (180x180), `web-app-manifest-192x192.png`, `web-app-manifest-512x512.png` (maskable); duplicate set in `/favicon`. The 192 px icon is the email logo (`server/emails/emailTheme.ts:3-5`); `apple-touch-icon.png` is the MCP/plugin logo.
- Product screenshots `public/app-screenshot{,-light,-dark}.png`, `public/demo.mp4`, `public/videos/*`, wedding page clips in `app/assets/wedding-page/`. `remotion/` is a separate Remotion project for rendered marketing videos.
- Header wordmark text is "A Seat Awaits", shortened to "ASA" on small screens (section 1.3). Internal/legacy name "Your Seat Awaits" survives in identifiers: package name `your-seat-awaits-supabase` (`package.json:2`), storage keys `ysa_*`.

### 8.7 Tone of voice

- Calm, plain, second person, short declaratives; reassurance over hype. Examples: "Seating charts and QR lookup without the chaos."; "Don't just look at it. Try it."; "One wedding. One price."; "Your reception, seated."; "Ready to find your seat?" (section 1.11).
- Price framing is always "one-time", "no subscription", "passes never expire".
- Empty and error states are instructive rather than apologetic: "Every seat is taken. Add a table or raise a table's capacity to seat more guests."; "Drag guests here or onto the table" (section 2A.4).
- Mandated wording: never "free demo"; it is "the sample app" / "Sample event" (`AGENTS.md:38-40`).
- No testimonials, ratings, or customer counts anywhere (section 1.11).
- Em dashes appear in source comments and as the empty-cell glyph in the help pricing table (`app/pages/help.vue:1026-1041`); user-facing sentences on the pricing and marketing pages use periods and commas.

---

## 9. iOS, Apple, and what a native client can call

### 9.1 Every place the web repo acknowledges a native app

| Where | What |
|---|---|
| `public/.well-known/apple-app-site-association` | `applinks` for app IDs `E57CY48622.heartlineeventsolutionsllc.A-Seat-Awaits` and `...A-Seat-Awaits.dev`; components `/invite/*`, `/auth/reset-password`, `/auth/reset-password*`, `/auth/confirm`, `/auth/confirm*`. No `webcredentials`, no `appclips`. `/r/*` (guest QR), `/events/*`, `/subscription` are not associated |
| `nuxt.config.ts:142-150` | Serves that file as `application/json`, `Cache-Control: public, max-age=3600` |
| `/auth/confirm` | Listed in the AASA and used as the redirect of the Edge verification email, but no `app/pages/auth/confirm.vue` exists, so on a device without the app (or on desktop) that link 404s (sections 1.12, 6) |
| Legal PDFs | Terms section 11 (App Store purchases billed by Apple, managed in Apple account settings, refunds via Apple, `reportaproblem.apple.com`); Privacy sections 2, 3, 6, 8, 20 (iOS app in scope, Apple as processor, PostHog on iOS, "We do not record session replays in the iOS app") (`server/utils/legal/termsContent.ts:112`, `server/utils/legal/privacyContent.ts:28,55,64,137,178-200,540`) |
| Supabase Edge Functions | All eight are written for iOS: `ai-import-guests`, `ai-import-floorplan`, `provision-sample-event`, `send-event-invitation`, `resend-event-invitation`, `send-verification-email`, `send-password-reset-email`, `resend-webhook` (headers of each `supabase/functions/*/index.ts`) |
| Migrations written for iOS | `20260619140000_event_seating_summary.sql`, `20260619140100_guest_party_partner_tags.sql`, `20260619140200_event_invite_rpcs.sql`, `20260619140300_event_collaborators_rpc.sql`, `20260621120000_ios_email_delivery_system.sql`, `20260806120000_swap_event_pass_rpc.sql`, `20260807120000_remove_room_colors.sql`, `20261126100000_guest_search_normalized_matching.sql` (iPhone curly apostrophe) |
| Schema | `event_passes.provider` (`stripe`/`apple`) and `apple_transaction_id`; in generated types only: `subscriptions.provider`, `apple_*` columns, `apple_notification_log` (sections 3, 4.7) |
| `server/api/admin/pass-usage.get.ts:10` | Advisory usage snapshot intended for Apple `CONSUMPTION_REQUEST` refund decisions |
| `shared/demo/sampleSeed.ts:11` | Notes the Edge Function carries a port of the seed |

What does not exist: no smart app banner (`apple-itunes-app`), no App Store badge or link, no "get the app" copy on any page, help article, email, or `llms.txt`; JSON-LD says `operatingSystem: 'Web'`; no StoreKit / App Store Server API / RevenueCat code; no push notification code; no deep-link handling for `/r/*`. Mentions of "iPhone/iPad/Safari" in `app/` are only platform sniffing for the Cmd-vs-Ctrl label and Safari storage/ITP comments (`FloorplanToolbar.vue:334`, `FloorplanCanvas.vue:1842`, `SampleEventTour.vue:141`, `app/utils/analytics.ts:49`).

Mobile web behaviour (details in 2A.5 and 2B.13): below 768 px the editor becomes a Guests/Tables two-tab UI with the canvas behind "View floor plan"; guest drag-and-drop is HTML5 drag, so phone seating relies on dropdowns and bulk assign; the canvas has no pinch-zoom handler.

### 9.2 Nuxt server API (`server/api`): auth mode per endpoint

How auth works: handlers call `serverSupabaseUser(event)` / `serverSupabaseClient(event)` from `@nuxtjs/supabase` (v2, `package.json`), which read the Supabase session from the `sb-*-auth-token` cookie. Only one handler has an explicit `Authorization: Bearer` fallback. (`node_modules` is absent from the snapshot, so the library's internals were not inspected; the classification below is from each handler's own code.) CORS (`server/middleware/cors.ts`) allows credentialed requests only from the site origin, localhost:3000-3002, and Vercel URLs; a native client sends no `Origin`, so CORS is not what blocks it. Global limit: 120 requests per IP per minute on `/api/*` except routes with their own limiter (`server/middleware/rate-limit.ts:17-33`).

| Group | Endpoints | Auth | Usable by a native client holding a Supabase JWT? |
|---|---|---|---|
| Public guest lookup | `GET /api/public/events/[token]`, `GET .../guests?q=`, `POST .../lookup`, `GET .../map` | None (QR token; service role inside) | Yes |
| Public pricing | `GET /api/billing/prices` | None | Yes (Stripe subscription prices only) |
| Invite preview | `GET /api/invite/[token]` | None (token) | Yes |
| Pre-sign-in auth | `POST /api/auth/request-password-reset`, `POST /api/auth/send-verification`, `GET /api/auth/verify` | None; rate limited | Callable, but they send web-format emails and links; iOS has its own Edge Functions |
| Onboarding email | `POST /api/onboarding/check` | Cookie, **with Bearer fallback** (`server/api/onboarding/check.post.ts:9-33`) | Yes. This is the only cookie endpoint that accepts Bearer |
| MCP | `/api/mcp` | Bearer MCP token or Supabase OAuth JWT with `client_id` claim, or same-origin cookie | Not with a normal app session JWT |
| Webhooks | `POST /api/stripe/webhook`, `/api/billing/webhook`, `/api/resend/webhook` | Provider signature | No |
| CSP | `POST /api/security/csp-report` | None | n/a |
| Dev only | `POST /api/emails/send-release`, `GET /api/onboarding/test` | 404 in production (test endpoint also accepts a service-key header) | No |
| Account | `POST /api/account/attribution`, `GET /api/account/collaborators`, `DELETE /api/account/collaborators/remove-from-all`, `.../remove-from-event`, `POST /api/account/delete`, `GET /api/account/export-data` | Cookie only | No |
| Admin | `GET /api/admin/pass-usage` | Cookie + `users.is_owner` | No |
| Auth/session | `GET /api/auth/session`, `POST /api/auth/sync-verification`, `POST /api/auth/reset-password` | Cookie only | No |
| Billing | `GET can-create-event`, `GET entitlement`, `GET me`, `GET passes`, `GET invoices`, `GET checkout-purchase`, `POST checkout`, `POST purchase-pass`, `POST preview-upgrade`, `POST change-plan`, `POST cancel`, `POST resume`, `POST portal`, `POST sync` (all under `/api/billing/`) | Cookie only | No |
| Events | `GET/POST /api/events`, `GET/DELETE /api/events/[eventId]`, `GET .../pass`, `GET .../stats`, `GET .../scan-activity`, `GET/PATCH/DELETE .../sharing`, `POST /api/events/invite`, `POST .../import-sample` | Cookie only | No |
| Groups | `GET/POST /api/events/[eventId]/groups`, `PATCH/DELETE .../groups/[groupId]` | Cookie only | No |
| Guests and import | `POST /api/guests`, `POST /api/import/{analyze,select-columns,confirm,execute,commit,names}`, `POST /api/events/[eventId]/import/names/{preview,commit}` | Cookie only | No (iOS uses `ai-import-guests`) |
| Exports | `GET .../guests/export.pdf`, `GET .../guests/export.xlsx`, `POST .../floorplan/export.pdf`, `POST .../qr-sign.pdf` | Cookie only (via `server/utils/guestExport.ts:9`, `floorplanExport.ts:86-99`, `qrSignData.ts:31-33`) | No. A native client must render these itself |
| AI floor plan | `POST /api/events/[eventId]/floorplan/ai-import` | Cookie only | No (iOS uses `ai-import-floorplan`) |
| Invites | `POST /api/invite/accept`, `GET /api/invite/pending` | Cookie only | No (iOS uses RPCs `accept_event_invitation`, `list_my_pending_invites`) |
| Canva | `POST /api/canva/start`, `GET /api/canva/status`, `GET /api/canva/callback` | Cookie + optional `CANVA_ALLOWED_EMAILS` allow-list (`server/utils/canva.ts:46-64`) | No |
| MCP sync | `POST /api/mcp/sync-access` | Cookie only | No |

Consequences for a direct-to-Supabase client:

- Anything the web enforces only inside these handlers is not enforced for the native client unless a trigger or RPC also enforces it: plan/pass guest caps on real events, subscriber event-count caps, the hourly AI rate limit, GA4 server-side events (`guest_import_completed`, `share_link_generated`), the Stripe-aware account deletion flow, the scan-activity recording done by `POST /api/public/events/[token]/lookup`, and the onboarding welcome email (reachable via Bearer on `/api/onboarding/check`).
- Things that are enforced in the database regardless of client: event-creation entitlement (`enforce_event_creation_entitlement`), the 30-guest sample cap (`guests_sample_cap`), collaborator caps and RPC-only invitations (`create_event_invitation_enforced`, `revoke_event_invitation_enforced`, `accept_event_invitation`), `show_tablemates` owner-only, sample-event immutability (section 3.4).

### 9.3 Supabase Edge Functions (Bearer JWT; iOS-reachable)

`supabase/functions/_shared/auth.ts:13-37` verifies `Authorization: Bearer <Supabase JWT>` via `auth.getUser()`; gateway `verify_jwt` is off so the function can return structured 401s. CORS is `*` with `authorization, x-client-info, apikey, content-type, x-correlation-id` (`_shared/cors.ts`).

| Function | Auth | Purpose |
|---|---|---|
| `ai-import-guests` | JWT | `{ eventId, text?, fileBase64?, filename? }` -> `{ ok, guests:[{full_name, needs_review, reason}], dropped, receivedLines, needsReviewCount, usedAi }`; extracts primary adult, partner, and children; `openai/gpt-5.6-luna` via Vercel AI Gateway |
| `ai-import-floorplan` | JWT | `{ eventId, fileBase64, filename?, contentType? }` -> plan rows in canvas pixels (24 px = 1 ft); same pipeline as the web endpoint (vendored copy of `shared/floorplan/*` under `lib/shared/`, kept in step with `sync-shared.sh`); `gpt-5.6-sol` |
| `provision-sample-event` | JWT | Creates the once-per-user DB sample "Emma & James's Wedding" |
| `send-event-invitation` | JWT | `{ eventId, inviteeName, inviteeEmail, role }`; everything else derived server-side |
| `resend-event-invitation` | JWT | Owner only, pending only, 60 s cooldown |
| `send-verification-email` | Public, rate limited per email and IP, 60 s cooldown | Branded verify email via Resend |
| `send-password-reset-email` | Public, rate limited, always generic response | Branded reset email |
| `resend-webhook` | Svix signature | Delivery status ledger and suppression |

RPCs intended for native use (`event_seating_summary`, `event_collaborators`, `list_my_pending_invites`, `accept_event_invitation`, `create_event_invitation_enforced`, `revoke_event_invitation_enforced`, `invitation_delivery_status`, `swap_event_pass`, `resolve_collaborator_names`, plus the anon QR pair `get_event_by_qr_token` / `search_guests_by_qr_token`) are catalogued in section 3.3.

---

## 10. Recent changes (inferred; the snapshot has no git history)

There is no `docs/` directory. Evidence used: migration timestamps, `review/README.md` ("What changed in 1.1.0"), `server/mcp/README.md`, legal "last updated" dates (`server/utils/legal/legalConfig.ts:17,24`), code comments, test file names, `marketing-reports/` (May and June 2026 PDFs). Several files referenced by comments or READMEs are absent from the snapshot: `server/utils/sampleEvent.ts`, `DEPLOYMENT.md`, `review/planner-tier-matrix.md` and the other review docs listed in `review/README.md:24-39` (only `README.md`, `manifest.json`, `mcp-test-playbook.md`, `screenshots/`, and two zips are present).

### 10.1 Newest first

| When (by migration or doc date) | Feature | Evidence |
|---|---|---|
| 2026-11-26 | Accent- and punctuation-insensitive guest name matching on the QR page (`guest_search_fold`; O'Brien with a curly apostrophe, hyphens, diacritics) | `supabase/migrations/20261126100000_guest_search_normalized_matching.sql`, `shared/guestQuery.ts` |
| 2026-11-25 | Only the owner can toggle "show tablemates" | `20261125120000_show_tablemates_owner_only.sql` |
| 2026-11-23 | Guest lookup activity ("scan activity") log and the `events.show_tablemates` opt-in; Privacy Policy re-dated the same day | `20261123120000_guest_lookup_activity.sql`, `shared/scanActivity.ts`, `server/api/events/[eventId]/scan-activity.get.ts`, `legalConfig.ts:24` |
| Undated (code only, no migration; tests present, sits alongside the November QR work) | QR page room map with highlighted table (`GuestTableMap.vue`, `shared/guestMap.ts`, `/api/public/events/[token]/map`); QR readiness card and guest preview (`shared/qrReadiness.ts`); QR welcome sign generator with 12 templates, 6 sizes, 6 colors and "Edit in Canva" (`shared/qrSign.ts`, `shared/canvaImport.ts`, `server/api/canva/*`); auto-seat "Seat the remaining N" with undo (`shared/autoSeat.ts`); analytics events for all of these (section 5) | files named; tests `qrReadiness.spec.ts`, `qrSign.spec.ts`, `qrSignPdf.spec.ts`, `scanActivity.spec.ts`, `guestMap.spec.ts`, `canvaImport.spec.ts`, `autoSeat.spec.ts` |
| 2026-09-04 | Saved floor-plan templates now keep decor shapes (`floorplan_templates.shapes_json`) | `20260904120000_floorplan_template_shapes.sql` |
| 2026-09-02 | AI floor plan import (photo/scan/PDF to rooms, tables, shapes) with attempt ledger `floorplan_import_attempts` and pass lifetime caps | `20260902120000_floorplan_import_attempts.sql`, `shared/floorplan/aiFloorplanImport.ts`, `server/api/events/[eventId]/floorplan/ai-import.post.ts`, `supabase/functions/ai-import-floorplan` |
| 2026-08-22 | MCP v1.1 hardening: atomic `mcp_*` RPCs; collaborator caps moved into SQL and invitations made RPC-only; pass payment ledger and checkout reservations (`event_pass_payments`, `event_pass_checkout_reservations`); Stripe webhook retry columns; broad RPC permission hardening | `20260822100000_mcp_atomic_entitlements.sql`, `20260822170000_security_and_query_hardening.sql` |
| 2026-08-10 | Analytics consent stored per account (`users.analytics_consent`) and a DB trigger that posts `real_event_created` / `sample_event_provisioned` to PostHog only with consent | `20260810230735_analytics_consent_gate.sql` |
| 2026-08-07 | Room colors retired (column kept, nulled) | `20260807120000_remove_room_colors.sql` |
| 2026-08-06 | `swap_event_pass` RPC for native clients; creation trigger now prefers a subscription before spending a pass | `20260806120000_swap_event_pass_rpc.sql`, `20260806130000_entitlement_before_pass_claim.sql` |
| 2026-07-18 | `users.is_owner` and the admin pass-usage endpoint | `20260718170000_add_users_is_owner.sql`, `server/api/admin/pass-usage.get.ts` |
| 2026-07-12 | Terms of Service re-dated (adds App Store purchase language); anon EXECUTE revoked on seven RPCs | `legalConfig.ts:17`, `20260712120000_revoke_anon_execute_hardening.sql` |
| 2026-07-03 to 07-04 | The "July 2026 pricing model": one-time Event Passes (Starter/Standard/Premium), passes never expire, pass-first purchase (buy before creating), pay-the-difference upgrades, no free plan for new users; DB sample events (`events.is_sample`) and `user_onboarding` (tour state) | `20260703090000_event_passes.sql` through `20260704140000_pass_first_purchase.sql`, `shared/billing/plans.ts` |
| Undated, after the July model (code only) | The web stopped provisioning DB sample events; signed-in web users get a browser-localStorage sample at `/events/sample` that is copied into their first real event (`import-sample`). iOS still provisions DB samples via the Edge Function | `server/api/auth/verify.get.ts:29`, `server/api/events/[eventId]/import-sample.post.ts`, `shared/demo/sampleSnapshot.ts`, `scripts/cleanup-nonbuyer-sample-events.sql` |
| 2026-06-19 to 06-21 | iOS support layer: `event_seating_summary`, `guests.party_size/partner_id/tags`, invite RPCs, `event_collaborators`, the Edge-Function email system (`email_delivery`, `email_rate_limits`, `email_suppressions`) | the five `202606191400xx` migrations and `20260621120000_ios_email_delivery_system.sql` |
| 2026-06-02 | ChatGPT app / MCP server first shipped (v1.0 with marketing tools; v1.1.0 is planner-only) | `20260602232534_mcp_marketing_tools.sql`, `review/README.md:8-14` |
| 2026-05-23 to 05-30 | Signup attribution columns, `conversion_log`, GA4/Ads server conversions, Core tier, `legacy_free` flag, realtime for shapes and events | `20260523000000_user_attribution.sql`, `20260524000000_conversion_log.sql`, `20260530000000_add_core_tier.sql`, `20260530010000_add_legacy_free_flag.sql`, `20260526*` |
| 2026-03-17 | Rooms added to realtime | `20260317000000_floorplan_rooms_realtime.sql` |
| 2026-01 | Self-improving AI guest import wizard and its learning tables, guest groups, floor plan rooms/templates, auth rate limiting, email events | `20260116*` through `20260131000000_floorplan_rooms.sql` |

### 10.2 Things a reader might expect to be on this branch that are not

Repo-wide grep (excluding `package-lock.json`) finds none of: `seat_index`, `assigned_seating` / `assignedSeating`, `show_seat_numbers` / `showSeatNumbers`, an "Assign seats" mode, place cards, escort cards, RSVP fields, a children field, event duplication, a grid-config column, a persisted QR template setting, referral/partner program code, StoreKit code. "assign seats" appears only as marketing prose (`nuxt.config.ts:46`, `app/pages/index.vue:72,421`). `seatIndex` exists only as a derived, non-persisted ordering in the 3D preview (`app/composables/useFloorPlan3DAdapter.ts:121-126`). If these features exist on the web's `dev` branch or only in the iOS app, this production snapshot does not contain them.

### 10.3 Stale or contradictory material inside the snapshot

- `.cursor/rules/050-floorplan-and-dnd.mdc` describes Liveblocks and CSS transforms; the code uses Supabase Realtime and Konva (section 2B). `.cursor/rules/020-ui-ux-tailwind.mdc` names `Base*` components that do not exist.
- `README.md` is still titled "Nuxt Minimal Starter"; `package.json` name is `your-seat-awaits-supabase`; `AGENTS.md` says Nuxt 4 (the task brief said Nuxt 3; `package.json` has `nuxt ^4.5.2`).
- `public/llms.txt:52` says "Heart Line Solutions LLC"; legal config says "Heartline Event Solutions LLC" (`nuxt.config.ts:193`).
- `app/pages/index.vue:357` says nothing in the sample carries over; the sample-to-event import does carry it over (section 2A.11).
- Refund policy: `STRIPE_SETUP.md` vs Terms section 11 (section 4.9).
- `elite` is "Pro" on the web but "Elite" in Edge Function and welcome-email copy; the Core welcome email still mentions a 14-day trial (sections 4.9, 6).
- `MCP_MANAGE_PLAN_URL` points at a `/pricing` page that does not exist (section 7.3).
