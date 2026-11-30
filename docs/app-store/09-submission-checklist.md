# Submission checklist

## Where this stands on 2026-11-30

**Resubmitted.** Version 1.0 build 15, the six Event Passes, the two Pro subscriptions and the subscription group went back to App Review on 2026-11-30 at 4:29 PM and show "Waiting for Review". You asked for this; it replaces the earlier instruction not to submit. Release is set to **manual**, so approval alone will not put the app on the store.

What it took on the day, beyond the forms:
- Both Apple agreements (Program License, Paid Apps) had new versions, which you accepted.
- App Store Connect required two China mainland declarations. At your direction, China mainland was removed from availability (174 countries or regions now) and both declarations (Security Assessment, AI Generated or Synthetic Content) were answered No.
- The walkthrough video is attached under App Review Information.

Watch for:
- **A request for a physical-device recording.** Apple asked for one; what is attached is a simulator recording, and the notes say so. The shot list below is for that case.
- **The demo account.** Its data was verified on production, but nobody has signed in to it in the app since it was seeded.
- **Purchases.** No purchase has been completed on build 15 in the sandbox.

What the video is: 3 min 30 s, recorded on 2026-11-30 in the iOS Simulator (iPhone 18 Pro, iOS 27.2) on the development build against staging, with idle pauses trimmed. It shows launch, sign-up, the purchase screen, the Pro subscription sheet (StoreKit test environment, cancelled), the sample event, auto-seat, the floor plan, QR sharing, guest lookup, Data & Privacy, account deletion, sign-in and the AI import permission sheet. The review notes say plainly that it is a simulator recording. Apple's message asked for a physical device, so they may ask again; the shot list below is for that case.

Done in App Store Connect: promotional text, description (labels every paid feature, the July 2.3.2 issue), keywords, App Review notes, manual release, the two new age rating questions (No, still 4+), the privacy label (Contacts and Photos or Videos added, eight data types), and build 15 selected in place of build 14. The six passes, two subscriptions and the subscription group are all "Ready for Review" in the same submission.

Not done: the attachment, screenshots (the existing ones are still in place), and Submit.

Build numbers: App Store Connect already held builds 5 to 14 for version 1.0, so the branch is build **15**, not 9. It was uploaded on 2026-11-30 after you accepted the updated Program License Agreement, and it is in TestFlight for the Dev Team group (production backend, debug hook absent).

Found while recording, not fixed:
- A brand-new account's sample event has 26 guests but its limit is 25, so Import opens with "Guest limit reached. This event has 26 of 25 guests on the Free plan." A reviewer who signs up instead of using the demo account would see it.
- On Delete Account the confirmation field and button sit behind the keyboard while typing; they reappear when the keyboard is dismissed.

### Recording shot list

Record on the TestFlight build 15, with a sandbox Apple Account:
1. Launch, create a new account, sign out, sign in as the demo account.
2. Open the demo wedding: Guests, Tables, More, Find Table.
3. Guests, Import, paste names, to show the AI permission sheet. Allow once.
4. More, Share Event, save the QR image, to show the Photos prompt.
5. Events, Create Event, to show the purchase screen with prices, terms and privacy links. Buy one pass and show Pro.
6. Account, Data & Privacy, Delete Account, on the throwaway account from step 1, not the demo account.

## The original checklist

The steps only you can do, in order. Nothing has been submitted, released or merged.

## Before you build

1. **Review the branch** `claude/ios-app-modernization-a9a38f` (build 15, on top of build 8) locally. It has not been pushed or merged. **Decide before pushing:** this repository is public on GitHub, and the branch describes a smaller billing hole that is still open (step 3). Push after the website fix, or strip that description first.
2. **Sign in as the demo account once.** The seed ([demo-account/seed-demo-event.sql](demo-account/seed-demo-event.sql)) was run on production on 2026-11-27 and the data was verified; the sign-in was not. If the event is ever deleted, re-run the script.
3. **The `stripe_customer_id` hole is closed (2026-11-30).** The guard on `legacy_free`, `is_owner`, `subscription_tier` and `subscription_status` is **live on production since 2026-11-27** ([migration](../../supabase/migrations/20261127000000_protect_user_billing_columns.sql)). `stripe_customer_id` was left writable so checkout keeps working: three website billing endpoints save it with the signed-in user's own session. The website change (lvlrb1/a-seat-awaits pull request 59) moved the nine writes to the service client and was merged to `dev`, `staging` and `main` on 2026-11-27 at your request; production is deployed. The second migration (`20261127010000_protect_user_stripe_customer_id.sql`) was applied to **staging on 2026-11-30** and verified there in a rolled-back transaction. It was applied to **production the same day**, with your approval, and verified the same way using the demo account. What is left: run one real checkout on the website to confirm the customer id is still saved, and update the status comment at the top of that migration file in the website repository, which still says it is not applied anywhere. An older open pull request, number 40, covers the same hole more broadly and now needs rebasing or closing. Also run one real checkout on the website to confirm nothing regressed; I verified with a code trace and database replays, not a purchase.
4. **Confirm the privacy policy names the AI providers** (OpenAI and Anthropic through Vercel AI Gateway) and says analytics are optional.

## App Store Connect: business

5. **Paid Apps Agreement is Active**, with tax and banking complete. In July this was the reason no products loaded for the reviewer.
6. **All eight in-app purchases are "Ready to Submit"** and attached to this version: six Event Pass consumables and Pro monthly and yearly, plus the subscription group and its localization.

## Build and test

7. **Archive** the "A Seat Awaits" scheme (Release, production) in Xcode 27.2 and upload build 15.
8. **TestFlight on a real iPhone:**
   - Sign in as the demo account and open the demo wedding.
   - Buy one Event Pass and Pro in the sandbox, then Restore Purchases. This was not possible in this pass.
   - Run AI import once to see the permission sheet, and decline it once.
   - Turn VoiceOver on and walk the Guests and Tables tabs.
   - If you have an iPhone Duo: open an event, unfold, drag a guest to a table, fold.

## App Store Connect: listing

9. Paste the **name, subtitle, keywords, promotional text and description** from [05-app-store-listing.md](05-app-store-listing.md). Check the keywords against Semrush first if you can; I could not.
10. Upload the **screenshots** from [screenshots/](screenshots/). Recapture or crop the two iPad shots (their status bar shows the Dev build name).
11. **App Privacy:** enter the answers in [07-privacy-and-compliance.md](07-privacy-and-compliance.md). The published label predates this build and needs Contacts, Photos or Videos and Purchase History added.
12. **Age rating:** answer the questionnaire (all None or No, 4+), including the new shared-location and dating questions due by January 12, 2027.
13. **App Review Information:** paste the notes from [06-app-review-notes.md](06-app-review-notes.md). Confirm the demo password in the sign-in fields still works.
14. Choose **manual release** if you want to control the launch day.

## Submit

15. Add the build, the in-app purchases and the subscription group to one submission and press **Submit for Review**.

## After approval, not blocking

- Add event editing (name, date, venue): the top remaining gap.
- Cancel Stripe subscriptions when an account is deleted from the app.
- Add a web page at `/auth/confirm` so verification emails work on a computer.
- Fix the ChatGPT app's `/pricing` link (the page is `/subscription`).
- Ask counsel about the Texas, Utah and Louisiana age-assurance laws.
