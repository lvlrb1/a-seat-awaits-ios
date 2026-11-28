# Work list, choices and plan

## Scored list

User value is 1 to 5 and weighted highest. "Required" means required for App Review (R), the iOS 27 SDK (S) or correct behaviour on iPhone Duo (D). Effort is for a two-person team. Risk is to existing website users, data and billing.

| # | Item | User value | Required | Effort | Risk | Done |
|---|---|---|---|---|---|---|
| 1 | Permission before sending guest lists or floor plans to third-party AI | 3 | R (5.1.2(i)) | S | None | Yes |
| 2 | Analytics off until opted in, honoring the website's saved choice; opt-out switch | 3 | R (5.1.1, 5.1.2) | M | None (reads and writes one existing column) | Yes |
| 3 | Fix the segmented control that fills a third of the screen on wide displays | 4 | R (2.1), D | S | None | Yes |
| 4 | Working demo account for App Review | 1 | R (2.1) | S | Low (one demo account's rows) | Yes, seeded on production |
| 5 | Accurate privacy manifest; pinned and locked SDK | 1 | R | S | None | Yes |
| 6 | Guest list beside the floor plan on the Duo inner display and iPad, state kept across folds | 5 | D | L | None | Yes |
| 7 | Header bands and bars correct with the Duo's side-mounted system bar | 3 | D | S | None | Yes |
| 8 | Two-column dashboard on wide displays | 3 | D | S | None | Yes |
| 9 | Auto-seat ("Seat the remaining N") | 5 | Parity | M | None (same writes as manual seating) | Yes |
| 10 | Drag a guest onto a table | 5 | Parity | M | None | Yes (two-pane layouts) |
| 11 | Website's analytics events on iOS | 2 (team value) | Brief | S | None | Yes |
| 12 | Tablemates opt-in on the share screen | 3 | Parity | S | None | Yes |
| 13 | Invite links through the server-enforced function | 2 | Correctness | S | Low | Yes |
| 14 | Guard plan and privilege columns on `users` | 0 for users, high for the business | Security | S | Medium (touches a shared table) | Yes, on production. `stripe_customer_id` left for a website change |
| 15 | Branded launch screen, large-text truncation fixes | 2 | Polish | S | None | Yes |
| 16 | Edit event name, date and venue | 4 | Parity | S | None | **No** |
| 17 | Live multi-user sync | 3 | Parity | L | Low | No |
| 18 | Printable QR welcome sign | 3 | Parity | M | None | No |
| 19 | Home Screen widget (countdown, seats filled) | 2 | Native | M | None | No |
| 20 | Offline editing with sync | 3 | Native | L | High (conflicts with web edits) | No |
| 21 | Push notifications (collaborator changes, RSVPs) | 2 | Native | L | Low | No |
| 22 | US-storefront link to web checkout | 1 | Optional | M | Medium (review, future commission) | No |
| 23 | 3D preview | 2 | Parity | L | None | No |
| 24 | Raise the Dynamic Type cap beyond the first accessibility size | 3 | Optional | M | None | No |
| 25 | Declared Age Range API (Texas, Utah, Louisiana) | 0 | Legal, not review | M | None | No |
| 26 | Move to PostHog 4.x | 0 | No | S | Low | No |

## Why these made the cut

1. **Items 1 to 5 are the review gates.** Each maps to a guideline the app did not meet, or to the single most common first-submission failure (a demo account that shows nothing).
2. **Items 6 to 8 are the iPhone Duo.** Item 3 was already a visible break there. Item 6 is the one place the larger display changes what a planner can do: seating is a two-list job (people and tables), and seeing both is the website's whole editor.
3. **Items 9 and 10 are the two things a couple would miss most coming from the website.** Seating 150 imported guests one tap at a time is the slow part; auto-seat does the first draft, drag and drop does the corrections.
4. **Items 11 to 15 are small and remove real inconsistencies** (measurement, a privacy switch the website has, a plan limit, a billing hole, rough edges).

## Why the others did not

| Item | Reason |
|---|---|
| 16 Edit event | The best next item. Left out only for time; it is not a review risk because nothing in the app implies it exists |
| 17 Live sync | A WebSocket client, conflict handling and presence UI. Weeks, not days, and the app is correct without it |
| 18 QR welcome sign | Twelve templates and a PDF layout engine to port. The QR image and link already share |
| 19 Widget | Needs a second target, an App Group and shared auth. A new extension is new review surface on a first submission |
| 20 Offline editing | The highest risk on the list: silent conflicts with edits made on the website. Today the app shows an offline banner and rolls back a change that could not be saved |
| 21 Push | Needs server senders that do not exist |
| 22 Web checkout link | Legal only in the US today, may carry a commission soon, and invites questions on a first review |
| 23 3D preview | Large, and of little use on a phone |
| 24 Larger text | Worth doing, but each fixed-height row needs a second layout. Do not declare the App Store "Larger Text" label until it is done |
| 25 Age range API | A legal decision for you. Apple does not gate review on it |
| 26 PostHog 4 | Released one week ago with breaking changes. 3.98.2 has no known issues |

## Plan, in the order it was built

The order gets the app submittable first, then correct on the Duo, then closer to the website.

### 1. Segmented control (S, done)
- **Problem:** `BrandSegmentedControl` is a `GeometryReader` with only a minimum height, so it took any height offered.
- **Now:** a fixed height that follows Dynamic Type.
- **Duo:** normal height on both displays.

### 2. AI permission (S, done)
- **Problem:** guest lists and floor plans were sent to OpenAI and Anthropic (through Vercel AI Gateway) with no disclosure.
- **Now:** the first time, a sheet says what is sent, who receives it and why, links the privacy policy, and offers Allow, Not Now and (for typed lists) Import Without AI. Stored per account, versioned, revocable in Account, Data & Privacy.
- **Design:** a standard large sheet; on the Duo inner display the system centers it and keeps it off the fold.
- **Approach:** `AIDataConsent` (UserDefaults), `AIConsentSheet`, gates in `ImportGuestsView` and `ImportFloorPlanView`.

### 3. Analytics consent and events (M, done)
- **Problem:** tracking with email for everyone, including people who declined on the web.
- **Now:** PostHog starts opted out. After sign-in the app reads `users.analytics_consent`. No answer yet shows a one-time card on the dashboard; either answer is written back to the same column, so the website honors it too. Session replay, tap autocapture, screen swizzling and GeoIP are off.
- **Events:** the website's names and properties, plus `platform: ios`. Nothing is captured before sign-in.

### 4. Privacy manifest, SDK pin, launch screen, build 9 (S, done)

### 5. Adaptive workspace (L, done)
- **Problem:** one pane at a time on every display.
- **Now:** `WorkspaceLayout`, a pure function of size class, size and the fold:

| Display | Arrangement |
|---|---|
| Every iPhone, Duo outer | Tabs: Guests, Tables, More |
| Duo inner opened flat, iPad | Guest list (38% of the width, 320 to 420 pt) beside the floor plan |
| Duo inner held upright | Floor plan above the guest list |
| Duo partly folded | The split lands exactly on the fold; nothing sits in the crease |

- **State:** both panes stay in the view tree in every arrangement and only their frames change, so selection, zoom, scroll position, search, filters and open sheets survive folding and tab switches.
- **More:** in the two-pane arrangements its options open from a toolbar button.

### 6. Dashboard, Account and Find Your Table on wide displays (S, done)
- Two columns of event cards from 700 pt of regular width (an even count also divides at the fold). Header bands run under the Duo's side bar; rows add the side safe areas back.

### 7. Auto-seat (M, done)
- A line-for-line Swift port of the website's `planAutoSeating`, pinned by 16 tests. One write per table, one undo, rollback on failure.

### 8. Drag to seat (M, done)
- Guest rows are draggable when the floor plan is beside the list. Tables light up as drop targets; a full table refuses with a haptic and a short message.

### 9. Tablemates switch, invite function, billing guard, demo seed (S each, done as noted)

### Next, in this order
1. Edit event name, date and venue (S).
2. In the website, save `stripe_customer_id` with the service client, then add it to the guard (S, website).
3. Raise the Dynamic Type cap (M).
4. QR welcome sign (M).
5. Live sync (L).
