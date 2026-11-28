# Submission checklist

The steps only you can do, in order. Nothing has been submitted, released or merged.

## Before you build

1. **Review the branch** `claude/ios-app-modernization-a9a38f` (build 9, on top of build 8) locally. It has not been pushed or merged. **Decide before pushing:** this repository is public on GitHub, and the branch describes a smaller billing hole that is still open (step 3). Push after the website fix, or strip that description first.
2. **Sign in as the demo account once.** The seed ([demo-account/seed-demo-event.sql](demo-account/seed-demo-event.sql)) was run on production on 2026-11-27 and the data was verified; the sign-in was not. If the event is ever deleted, re-run the script.
3. **Close the remaining `stripe_customer_id` hole (website).** The guard on `legacy_free`, `is_owner`, `subscription_tier` and `subscription_status` is **live on production since 2026-11-27** ([migration](../../supabase/migrations/20261127000000_protect_user_billing_columns.sql)). `stripe_customer_id` was left writable so checkout keeps working: three website billing endpoints save it with the signed-in user's own session. The website change (lvlrb1/a-seat-awaits pull request 59) moved the nine writes to the service client and was merged to `dev`, `staging` and `main` on 2026-11-27 at your request; production is deployed. What is left: run one real checkout, then apply the second migration (`20261127010000_protect_user_stripe_customer_id.sql`) to staging and to production. An older open pull request, number 40, covers the same hole more broadly and now needs rebasing or closing. Also run one real checkout on the website to confirm nothing regressed; I verified with a code trace and database replays, not a purchase.
4. **Confirm the privacy policy names the AI providers** (OpenAI and Anthropic through Vercel AI Gateway) and says analytics are optional.

## App Store Connect: business

5. **Paid Apps Agreement is Active**, with tax and banking complete. In July this was the reason no products loaded for the reviewer.
6. **All eight in-app purchases are "Ready to Submit"** and attached to this version: six Event Pass consumables and Pro monthly and yearly, plus the subscription group and its localization.

## Build and test

7. **Archive** the "A Seat Awaits" scheme (Release, production) in Xcode 27.2 and upload build 9.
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
