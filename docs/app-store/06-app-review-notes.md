# App Review notes and demo account

## Demo account

| | |
|---|---|
| Email | `ios-reviewer@aseatawaits.com` |
| Password | Already saved in App Store Connect's sign-in fields (App Review Information). It is deliberately not written in this repository |
| Environment | Production |
| State before 2026-11-27 | Empty: no events, passes or subscriptions. Its sample event had been deleted, and the sample is only ever provisioned once |
| State now (seeded on production 2026-11-27, with your go-ahead) | One event, "Emma & James's Wedding" (June 12, 2027, The Astorian, Houston): a 60 x 44 ft ballroom, a head table and eight rounds, a dance floor, band, bar, cake and gift tables, 72 guests in six groups with couples linked and dietary notes, every guest seated, a guest QR link, and a complimentary Premium Event Pass attached, which unlocks AI import, collaboration and export |

### Seeding it

[demo-account/seed-demo-event.sql](demo-account/seed-demo-event.sql) does all of that in one run. It only touches rows owned by the demo account and does nothing if the event already exists. It was run on staging and produced 72 guests, 72 seated, 34 partner links, 9 tables, 5 shapes and one Premium pass attached.

It was run on **production on 2026-11-27**, after you approved it. Checked afterwards with the account's own permissions (row-level security): 1 event, 72 guests, none unseated, at most 8 at a table, 9 tables, 5 shapes, 1 room, and one Premium pass attached with no unused pass left over.

One step remains: sign in to the app as the demo account and confirm the event opens. I checked the data, not the sign-in.

Because that account has no second pass, tapping Create Event shows the paywall, which is where the reviewer can test purchasing in the sandbox.

## Notes for App Review

Saved in App Store Connect (App Review Information, Notes) on 2026-11-30. [3984 of 4,000 characters]

The notes answer the eight items in Apple's Guideline 2.1 "Information Needed" message of August 14, 2026. Item 1 describes the walkthrough video in [review-recording/](review-recording/) (kept out of git): 3 min 30 s, recorded in the iOS Simulator on the development build against staging, and the notes say so. Apple asked for a physical-device recording, so they may ask again. **The video still has to be attached** under App Review Information, Attachment.

```
This note answers the eight items in your Guideline 2.1 request of August 14, in the same order.

1. SCREEN RECORDING
Attached below (3 min 30 s, idle pauses trimmed). It was recorded in the iOS Simulator (iPhone 18 Pro, iOS 27.2), not on a physical device, using a development build of this same code connected to our staging server, so the data in it is test data. Its purchase sheet is labeled "Xcode" because it uses the StoreKit test environment. It shows launch, account creation, the purchase screen and subscription sheet, the sample event (guests, floor plan, QR sharing, guest lookup), Data & Privacy, account deletion, sign-in, and the AI import permission prompt.

2. DEVICES TESTED
This build: iOS 27.2 Simulator on iPhone 17e, iPhone 18 Pro, iPhone 18 Pro Max, iPhone Duo and iPad Pro 13-inch. Earlier builds of version 1.0 were used on physical devices through TestFlight.

3. WHAT THE APP DOES AND WHO IT IS FOR
A Seat Awaits is a seating-chart planner for couples planning a wedding and for event planners and venues. In the app a host lays out a floor plan to scale, imports a guest list, assigns guests to tables, and shares a QR code so guests can look up their own table. It is the native companion to our website, aseatawaits.com, and both use the same account.

4. HOW TO ACCESS THE MAIN FEATURES
Sign in with the demo account in the fields above. Sign-in is email and password only; there is no third-party login. The account opens on "Emma & James's Wedding", a finished chart with 72 seated guests.
- Guests tab: search, filter, tap a guest to change their seat. Import takes pasted names.
- Tables tab: the floor plan. Tap a table to select it, drag to move, pinch to zoom.
- More tab: Share Event (guest QR code), Export, Collaborators.
- Find Table tab: the lookup guests use. Search "Emma".
- On iPad and iPhone Duo's inner display the guest list sits beside the floor plan.
- Account deletion: Account tab, Data & Privacy, Delete Account. Please do not delete the demo account.

5. EXTERNAL SERVICES
- Supabase: sign-in, database and server functions.
- Apple In-App Purchase (StoreKit 2): every purchase in the app.
- OpenAI and Anthropic, through Vercel AI Gateway: AI import only. Before first use the app shows what is sent, who receives it and why, and asks permission (5.1.2(i)). It can be withdrawn in Account, Data & Privacy.
- Resend: account and invitation emails.
- PostHog: usage analytics, off until the user opts in. No tracking and no advertising.
- Stripe is used only on our website, never in the app.

6. REGIONS
The app works the same in every region. It is in English.

7. REGULATED CONTENT
None. Not a regulated industry, and no protected third-party material.

8. IN-APP PURCHASES
Creating an event requires one of:
- Event Pass, a consumable for one event that never expires: Starter (up to 50 guests), Standard (up to 150, with AI import), Premium (up to 500, with AI import and collaboration). Three more consumables upgrade a pass to a higher tier.
- Pro, an auto-renewing subscription, monthly or yearly, for planners and venues: up to 100 events, 1,000 guests per event, AI import and collaboration.
Where: Events tab, Create Event. The demo account has no unused pass, so the purchase screen appears, with Restore Purchases, Terms of Use and Privacy Policy at the bottom. Also Account tab, Plan & Billing. Pass upgrades are in an event's More tab; the demo event is on the top tier, so it shows none.
The demo event has a complimentary Premium pass, so AI import, collaboration and export are unlocked on it.

CUSTOMERS WHO BOUGHT ON OUR WEBSITE (guideline 3.1.3(b))
Some customers bought the same passes or subscription on our website before the app existed. The app honors that access and shows their plan as read-only status, so they are never charged twice. Every tier sold on the website is also sold in the app through In-App Purchase. The app has no links to any other payment method.

CONTACT
support@aseatawaits.com
```

Before resubmitting, check three statements against what is true on the day:
- The demo event exists (run the seed first).
- The paywall is reachable from Create Event for the demo account (it is, as long as the account has no unused pass).
- The review contact details in App Store Connect are current.
