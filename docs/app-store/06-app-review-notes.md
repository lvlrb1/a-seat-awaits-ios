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

Saved in App Store Connect (App Review Information, Notes) on 2026-11-30. [3737 of 4,000 characters]

The notes are laid out as answers to the eight items in Apple's Guideline 2.1 "Information Needed" message of August 14, 2026, which was still unanswered. Items 1 and 2 refer to a screen recording made on a physical iPhone. **That recording does not exist yet.** Attach it under App Review Information, Attachment, before resubmitting, or reword items 1 and 2.

```
This note answers the eight items in your Guideline 2.1 request of August 14, in the same order.

1. SCREEN RECORDING
Attached under Attachment below. Recorded on a physical iPhone running this build, starting from launch.

2. DEVICES TESTED
The physical iPhone in the recording, and iOS 27.2 on iPhone 17e, iPhone 18 Pro, iPhone 18 Pro Max, iPhone Duo and iPad Pro 13-inch.

3. WHAT THE APP DOES AND WHO IT IS FOR
A Seat Awaits is a seating-chart planner for couples planning a wedding and for event planners and venues. Seating is usually worked out in spreadsheets and on paper. In the app a host lays out a floor plan to scale, imports a guest list, assigns guests to tables, and shares a QR code so guests can look up their own table. It is the native companion to our website, aseatawaits.com, and both use the same account.

4. HOW TO ACCESS THE MAIN FEATURES
Sign in with the demo account in the fields above. Sign-in is email and password only; there is no third-party login. The account opens on "Emma & James's Wedding", a finished chart with 72 seated guests. No sample files are needed.
- Guests tab: search, filter, tap a guest to change their seat. Tap Import and paste a few names to try guest import.
- Tables tab: the floor plan. Tap a table to select it, drag to move, pinch to zoom.
- More tab: Share Event (guest QR code), Export, Collaborators.
- Find Table tab: the lookup guests use. Search "Emma".
- On iPad and on iPhone Duo's inner display the guest list sits beside the floor plan, and a guest can be dragged onto a table.
- Account deletion: Account tab, Data & Privacy, Delete Account. Please do not delete the demo account.

5. EXTERNAL SERVICES
- Supabase: sign-in, database and server functions.
- Apple In-App Purchase (StoreKit 2): every purchase in the app.
- OpenAI and Anthropic, through Vercel AI Gateway: AI import only. Before first use the app shows what is sent, who receives it and why, and asks for permission (guideline 5.1.2(i)). Permission can be withdrawn in Account, Data & Privacy.
- Resend: account and invitation emails.
- PostHog: usage analytics, off until the user opts in. No tracking and no advertising.
- Stripe is used only on our website, never in the app.

6. REGIONS
The app works the same in every region. It is in English.

7. REGULATED CONTENT
None. The app is not in a regulated industry and contains no protected third-party material.

8. IN-APP PURCHASES
Creating an event requires one of:
- Event Pass, a consumable for one event that never expires: Starter (up to 50 guests), Standard (up to 150, with AI import), Premium (up to 500, with AI import and collaboration). Three more consumables upgrade a pass to a higher tier.
- Pro, an auto-renewing subscription, monthly or yearly, for planners and venues: up to 100 events, 1,000 guests per event, AI import and collaboration.
Where to find them: Events tab, Create Event. The demo account has no unused pass, so the purchase screen appears, with Restore Purchases, Terms of Use and Privacy Policy at the bottom. Also Account tab, Plan & Billing. Pass upgrades are in an event's More tab under Upgrade Pass; the demo event is already on the top tier, so it shows none.
The demo event has a complimentary Premium pass, so AI import, collaboration and export are unlocked on it.

CUSTOMERS WHO BOUGHT ON OUR WEBSITE (guideline 3.1.3(b))
Some customers bought the same passes or subscription on our website before the app existed. The app honors that access when they sign in and shows their plan as read-only status, so they are never charged twice. Every tier sold on the website is also sold in the app through In-App Purchase. The app contains no links to any other payment method.

CONTACT
support@aseatawaits.com
```

Before resubmitting, check three statements against what is true on the day:
- The demo event exists (run the seed first).
- The paywall is reachable from Create Event for the demo account (it is, as long as the account has no unused pass).
- The review contact details in App Store Connect are current.
