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

Paste into App Store Connect, App Review Information, Notes. [2,960 of 4,000 characters]

```
WHAT THE APP DOES
A Seat Awaits is a seating-chart planner for weddings and events. A host lays out a floor plan, imports a guest list, assigns guests to tables, and shares a QR code so guests can look up their table. It is a native companion to our website, aseatawaits.com, and both use the same account.

SIGNING IN
Use the demo account in the sign-in fields above. Sign-in is email and password only; there is no third-party or social login.

WHAT YOU WILL SEE
The demo account opens on "Emma & James's Wedding", a finished chart with 72 seated guests.
- Guests tab: search, filter, tap a guest to change their seat.
- Tables tab: the floor plan. Tap a table to select it, tap again for its guests, drag to move, pinch to zoom.
- More tab: Share Event (guest QR code), Export, Collaborators.
- Find Table tab: the lookup guests use. Search "Emma".
On iPad and on iPhone Duo's inner display the guest list appears beside the floor plan, and a guest can be dragged onto a table.

PAID FEATURES AND PURCHASING
The app is free to download. Creating an event requires either an Event Pass (consumable in-app purchase, one event, never expires; Starter, Standard, Premium) or the Pro auto-renewing subscription (monthly or yearly). Upgrading a pass to a higher tier is also an in-app purchase.
- The demo event already has a complimentary Premium pass, so AI import, collaboration and export are unlocked on it.
- To see purchasing: Events tab, Create Event. The demo account has no unused pass, so the paywall appears. Restore Purchases, Terms of Use and Privacy Policy are at the bottom of that screen.
- All digital purchases in the app use In-App Purchase. There are no links to any other payment method.

CUSTOMERS WHO BOUGHT ON OUR WEBSITE
Some customers bought the same passes or subscription on our website before the app existed. Under guideline 3.1.3(b) the app honors that access when they sign in. A customer with an active website subscription sees their plan as read-only status instead of purchase buttons, so they are never charged twice. Every tier sold on the website is also sold in the app through In-App Purchase.

AI IMPORT AND DATA SHARING
AI import sends the guest list or floor plan the user chooses to third-party AI services (OpenAI and Anthropic, through Vercel AI Gateway) to read it. Before the first use the app shows what is sent, who receives it and why, and asks for permission (guideline 5.1.2(i)). To see it: Guests tab, Import, paste a few names, Submit. The permission can be withdrawn in Account, Data & Privacy.

ANALYTICS
Usage analytics are off until the user opts in, and can be turned off in Account, Data & Privacy. The app does not track users and has no advertising.

DELETING AN ACCOUNT
Account tab, scroll to the bottom, Delete Account. It asks for a typed confirmation and deletes the account and its data from within the app. Please do not delete the demo account during review.

CONTACT
support@aseatawaits.com
```

Before pasting, check three statements against what is true on the day:
- The demo event exists (run the seed first).
- The paywall is reachable from Create Event for the demo account (it is, as long as the account has no unused pass).
- The review contact details in App Store Connect are current.
