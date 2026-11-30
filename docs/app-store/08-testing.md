# How this was tested

Tested 2026-11-27 with Xcode 27.2 and the iOS 27.2 SDK, against the staging backend. This page separates what was run from what was only read or reasoned about, and lists what was not tested at all.

## Automated

| Check | Result |
|---|---|
| Unit tests | **252 passing** (205 before this pass, 47 added). Run on iPhone 18 Pro and iPhone Duo (both iOS 27.2). The 205 original tests were also run on iPhone 17 Pro (iOS 27.0) as a baseline before any change |
| Debug build | Succeeds, zero warnings in app code (three pre-existing warnings fixed) |
| Release build (production configuration) | Succeeds. The debug launch hook's keys are absent from the binary |
| Plists | `Info.plist` and `PrivacyInfo.xcprivacy` pass `plutil -lint` |

New tests cover: the workspace arrangement on each iPhone size, both Duo displays, both folded poses, iPad widths and degenerate sizes (`WorkspaceLayoutTests`); drag-and-drop rules; the auto-seat port, including couples, groups, full rooms and determinism (`AutoSeatTests`); AI and analytics consent storage and the website's event names (`ConsentTests`).

## On simulators

| Device | What was looked at |
|---|---|
| iPhone 17e (390 x 844, the smallest current iPhone) | Dashboard, guests and floor plan; guests and Account at an accessibility text size |
| iPhone 18 Pro (402 x 874) | Dashboard, guests, floor plan, Find Your Table, Account; floor plan in dark mode; guests in dark mode at an accessibility text size |
| iPhone 18 Pro Max (440 x 956) | Guests, floor plan, Find Your Table |
| iPad Pro 13" | Two-pane workspace, two-column dashboard, Find Your Table |
| iPhone Duo, outer display | Welcome, sign-in, dashboard, guests, floor plan, import, AI permission sheet |
| iPhone Duo, inner display flat | Dashboard, two-pane workspace, Account, Find Your Table |
| iPhone Duo, inner display upright | Stacked workspace |
| iPhone Duo, half folded | Workspace split on the fold |

### iPhone Duo specifics

| Scenario | Result |
|---|---|
| Unfold with the dashboard open | Same screen, re-laid out in two columns |
| Fold with an event open on the floor plan | Same event, Tables tab selected, zoom level kept |
| Open, half fold, close in sequence with an event open | Side by side, then split on the fold, then tabs. No reload |
| Drag a guest from the list onto a table (inner display) | Guest seated, count updated, undo offered |
| System bars on the side edge | Back, export, add and more buttons and the tab bar all reachable |

The tap on Undo after the drag test came after the snackbar had timed out, so **undo after a drag was not confirmed** in the two-pane layout. It uses the same code path as every other seat change. The test seat was reverted by hand.

## What was verified against the backend

| Item | How |
|---|---|
| Sign in, dashboard, workspace, floor plan, guest list | Run against staging |
| `create_event_invitation_enforced` | Same signature on staging and production; called on staging as an event owner in a rolled-back transaction |
| Plan-column guard | Staging: allowed columns pass, each guarded column is refused, a user-session `stripe_customer_id` write passes, and a service-role subscription write still syncs the plan onto the user row. Production (after you approved it): the same user-row checks, using the demo account, all in rolled-back transactions. No real browser checkout was run on either |
| Demo seed script | Run on staging: 72 guests, 72 seated, 34 partner links, 9 tables, 5 shapes, Premium pass attached |
| Privacy, terms, help and universal-link URLs | All returned 200 |

## Not tested

Say so plainly rather than let the list above imply more than it covers.

| Not tested | Why | What to do |
|---|---|---|
| **StoreKit purchases, Restore, refunds** | No sandbox account or device; Xcode's local StoreKit transactions are rejected by the server's signature check | Buy each product once on TestFlight |
| **Offline and slow network** | No network conditioning was applied. The offline banner and rollback code exist and are unchanged | Try airplane mode mid-edit on a device |
| **VoiceOver** | Not run. Labels, hints and non-gesture alternatives are in code | Walk the main flows by ear |
| **The analytics opt-in card and the Data & Privacy switches** | Built and unit-tested for storage, but I did not see them on screen. The staging account already had an answer, so the card did not show | Open Account, Data & Privacy once; sign in with an account that has never answered |
| **Auto-seat applied to real data** | The button was seen on screen and the algorithm has 16 tests, but I did not press it on an event (it would have seated 235 test guests) | Press it on a scratch event |
| **Tablemates switch** | Not opened on screen | Open Share Event as an owner |
| **AI import end to end after "Allow"** | The permission sheet was reached and seen; the request beyond it was not sent | Run one import |
| **iPhone Air, iPhone 17** | Covered by the tests' size table and by neighbours on either side, not run | Optional |
| **A physical iPhone Duo** | Simulator only | If you have one |
| **Production backend** | Everything ran against staging. The Release build was compiled, not run | TestFlight |

## Added on 2026-11-30, while recording the App Review walkthrough

Seen working on the iPhone 18 Pro simulator (iOS 27.2), development build, staging:

| Item | Result |
|---|---|
| Sign-up with a new account | Works; lands on the dashboard with the sample event |
| Analytics opt-in card, and the Data & Privacy switches | Both shown; "No Thanks" leaves analytics off |
| Purchase screen | Products and prices load from the StoreKit test file; the Pro yearly sheet opens and cancels cleanly. No purchase was completed |
| Auto-seat on real data | "Seat the remaining 4" seated 4 guests, with Undo offered |
| Tablemates switch | Turns on, with the confirmation line |
| In-app account deletion | Deleted the throwaway account end to end; the database rows are gone |
| Sign-in with an existing account | Works |
| AI import permission sheet on iPhone | Shown after Submit; "Not Now" returns to the form. Nothing was sent to AI |

Still not tested: a completed purchase, Restore, offline, VoiceOver, a physical device, and anything against production.

## Environment notes

- The Duo simulator needs the iOS 27.1 runtime or later; 27.2 was downloaded for this.
- I could drive only the simulators you had already approved (iPhone Duo and one iPhone 17 Pro). The others were checked through a debug-only launch hook that signs a development build in and opens a named screen from the command line, then a screenshot. That hook is compiled out of Release.
