# App Store Review research for "A Seat Awaits" (as of 2026-11-27)

All pages were fetched live on 2026-11-27. Guideline text is paraphrased, not quoted.
Labels used below:

- **[Apple]** = read directly on an Apple page (developer.apple.com) today.
- **[3P]** = third-party source (news, law-firm, blog, forum post by a developer). Treat as lower confidence.
- **[Judgment]** = my interpretation or recommendation, not stated by any source.

---

## 0. Version and change log of the guidelines

- **[Apple]** The guidelines page footer says **Last Updated: October 16, 2026** (links to news id 92th7e5i).
  https://developer.apple.com/app-store/review/guidelines/
- **[Apple]** Guideline updates noted on https://developer.apple.com/news/ in the last 13 months:
  - **Nov 13, 2025** (id ey6d8onl): 5.1.2(i) now names third-party AI explicitly (disclose and get explicit permission before sharing personal data); new 4.1(c) (no other developer's icon, brand or product name in your icon or name); 1.2.1(a), 4.7 changes; 2.5.10 deleted.
  - **Feb 6, 2026** (id d75yllv4): random or anonymous chat is covered by 1.2.
  - **Jun 8, 2026** (id a233fmpw): Introduction (kid and teen safety wording), 1.2 (developer responsible for removing violating content), 4.3(a) and 4.3(b) rewritten with examples of saturated and low-effort categories, 4.5.3 (Live Activities may not be used for spam).
  - **Oct 16, 2026** (id 92th7e5i and vvzx6cul): 1.2 now names AI content creation apps and nonconsensual intimate imagery; new **2.3.14** (creative assets, no specific or discounted pricing in them); new **2.5.19** (no hidden, dormant or undocumented features, moved out of 2.3.1); 3.1.1(a) reworded (Music Streaming entitlement folded into the External Purchase Link bullet; link may go to a "permitted destination"); Section 5 intro; "Before You Submit" and "After You Submit" got links to the new App Review Help pages.
- **[Apple]** Other 2026 platform news that affects a first submission:
  - Minimum SDK: iOS 26 SDK required since Apr 28, 2026; **iOS 27 SDK required from April 2027** (ids ueeok6yw, k1mtkt1k).
  - **iPhone Duo** (foldable) on sale Oct 23, 2026, runs iOS 27.1. Duo screenshots become required in April 2027 (news id kkphp5qo says all submissions; the screenshot spec page says apps using the iOS 27.1 SDK or later; the two Apple pages differ).
  - Age rating questionnaire: social media capability questions required since Sept 2026 (id tlur8uvi); new "Shared Location" and "Dating and Relationships" descriptors must be answered when submitting from Nov 16, 2026 and by all apps by Jan 12, 2027 (id yxkh08us).
  - Age assurance laws: Texas SB 2420 has applied to new Apple Accounts in Texas since Jun 4, 2026 (id sg176nne); Utah since May 6, 2026 and Louisiana since Jul 1, 2026 (id f5zj08ey). Apple's Q&A says the App Review process itself did not change because of these laws, but the developer is responsible for its own legal compliance (Declared Age Range API, PermissionKit significant-change API). https://developer.apple.com/support/age-assurance
  - EU: unified business terms effective Oct 1, 2026 (id gmws0jgp). Brazil: alternative payments and marketplaces from iOS 26.5 (id dhwadr2x). Japan: MSCA changes from iOS 26.2 (Dec 17, 2025). China commission 25%/12% from Mar 15, 2026. Taiwan 26% from Oct 31, 2026.
  - New App Review Help section with guideline-reference pages (2.3.3 screenshots, 4.1 copycats, 5.1.1 account deletion, 5.1.1 purpose strings) and "before submitting" pages.

---

## 1. Guideline-by-guideline for this app

Source for every row unless noted: **[Apple]** https://developer.apple.com/app-store/review/guidelines/ . "What to do" is **[Judgment]** applied to the app as described in the brief.

### Safety

| # | Requires (paraphrase) | What this app must do |
|---|---|---|
| 1.2 User-generated content | Apps that let users create, upload or share content need filtering, a report mechanism with timely response, the ability to block abusive users, and published contact info. The Oct 2026 text names social media, UGC platforms and AI content creation apps. | Collaboration here is private and invite-only (an owner shares an event with named collaborators), not public posting, so 1.2 is unlikely to be the reviewer's focus. Not confirmed by Apple anywhere. Cheap insurance: owner can remove a collaborator (that is the "block"), a visible "Report a problem / contact support" entry, and a working support contact. Say in review notes that there is no public or anonymous content. |
| 1.5 Developer information | App and Support URL must give users an easy way to reach you. | Support URL must resolve and show a contact method. |
| 1.6 Data security | Appropriate security for user data. | Nothing special; keep secrets out of the binary. |

### Performance

| # | Requires | What this app must do |
|---|---|---|
| 2.1(a) App completeness | Final build, all metadata and URLs working, no placeholder content, tested on device, demo account supplied and backend live. A demo mode instead of a demo account needs Apple's prior approval. | Demo account that works and does not expire; production Supabase and edge functions live during review; no placeholder or "coming soon" screens; every link (privacy, terms, support) resolves. |
| 2.1(b) | In-app purchases must be complete, visible to the reviewer and functional; explain in notes any configured IAP the reviewer cannot find. | Because web payers see no purchase UI, the demo account must be one with **no** web entitlement so the paywall is reachable. Notes must say where each product appears. |
| 2.3 / 2.3.1(a) | Metadata, privacy info, description, screenshots must reflect the real app. New features must be described specifically in Notes for Review; misleading marketing or false prices are grounds for removal. | Specific review notes (see section 4 checklist). |
| 2.3.2 | Description, screenshots and previews must make clear which featured items require additional purchase. | State in the description which features need an Event Pass or Pro. (Your earlier rejection history flags this as still open.) |
| 2.3.3 | Screenshots show the app in use. The new help page says more than half of the screenshots per device must show the app in use. | No login-only or splash screenshots; majority in-use; match the current UI. |
| 2.3.6 | Answer the age rating questionnaire honestly. | Answer the new social media, shared location, dating questions (all "no" for this app as described). |
| 2.3.7 | Unique name, accurate keywords, no trademarked terms or popular app names, **no pricing** in name, subtitle, screenshots or previews. Name max 30 characters. | No competitor names (The Knot, Zola and so on) in keywords; no prices or "free" claims in subtitle or screenshots. |
| 2.3.10 | Focus on the Apple experience; no names, icons or imagery of other mobile platforms or alternative marketplaces in app or metadata. | No Android or Google Play references. Saying the service also works on the web is not what this rule targets, but do not show web prices or "buy on our site" (that is 3.1.1). |
| 2.3.12 | "What's New" must describe significant changes. | Applies to updates. |
| 2.3.14 (new) | Creative assets (product page header, search assets) follow metadata rules; no specific or discounted pricing. | Only if you use the new assets. |
| 2.4.1 | iPhone apps should run on iPad whenever possible. | Test on iPad even if iPhone-only (see section 4). |
| 2.5.1 | Public APIs only; run on the shipping OS; phase out deprecated APIs. | Build with the current SDK. |
| 2.5.2 | Self-contained; no downloading code that changes features. | Server-side LLM parsing returns data, not code. Fine. |
| 2.5.4 | Background modes only for their intended purpose. | Do not declare unused UIBackgroundModes. |
| 2.5.5 | Must work on IPv6-only networks. | No hard-coded IPv4 addresses. |
| 2.5.6 | Web browsing must use WebKit. | Use SFSafariViewController or WKWebView for any web page (also 5.1.1(vii): Safari view controller must be visible, not hidden). |
| 2.5.14 | Explicit consent and a clear indication when recording or logging user activity, including screen recordings and other user input. | **Check PostHog session replay.** If session recording is enabled in the iOS SDK, either turn it off or add explicit consent. Plain event analytics is a privacy-label and privacy-policy matter. |
| 2.5.19 (new) | No hidden, dormant or undocumented features. | The paywall being hidden for web payers, any feature flags, and AI import must all be described in review notes so nothing looks concealed. |

### Business

| # | Requires | What this app must do |
|---|---|---|
| 3.1.1 In-app purchase | Unlocking features or content in the app must use IAP; no license keys, QR codes or other own mechanisms. IAP credits may not expire; provide a restore mechanism for restorable purchases. | Event Passes and Pro sold through StoreKit: compliant. An unused Event Pass must never expire. Add "Restore Purchases" on the paywall and in settings. Tell the reviewer that consumed passes are stored on the account server-side (reviewers have flagged consumables that behave like permanent unlocks without restore [3P]). The guest "Find Your Table" QR is a lookup, not an unlock; say so in notes and attach a sample QR code (Apple's "Before You Submit" list mentions sample QR codes). |
| 3.1.1(a) Link to other purchase methods | Developers may apply for entitlements to link to a permitted destination. The entitlements are **not required** for buttons, links or calls to action in **United States storefront** apps. In all other storefronts without an entitlement, app **and metadata** may not include buttons, external links or other calls to action toward non-IAP purchasing. | See section 2. |
| 3.1.2(a) | Auto-renewable subscriptions must give ongoing value, last at least 7 days, work on all the user's devices; may be offered alongside one-time purchases; no extra tasks to get what was paid for; no scammy or bait-and-switch tactics. | Pro qualifies as SaaS. Offering Event Passes next to Pro is explicitly allowed. |
| 3.1.2(b) | Seamless upgrade and downgrade; users must not be able to subscribe to multiple variations of the same thing by accident. | A Stripe Pro subscriber must not be able to also buy Apple Pro (your hidden paywall handles this). Also block web checkout for users with an active Apple subscription. |
| 3.1.2(c) | Before asking a customer to subscribe, clearly describe what they get for the price, and meet Schedule 2 of the license agreement. | See "Paywall and metadata checklist" below. |
| 3.1.3 (intro) | Apps in this section may not, inside the app, encourage a non-IAP purchasing method, except on the US storefront and under 3.1.1(a)/3.1.3(a). Communications **outside** the app (email) about other purchase methods are allowed. | You may email your users about web pricing. |
| 3.1.3(a) Reader | Only for previously purchased magazines, newspapers, books, audio, music, video. | Does not apply. |
| 3.1.3(b) Multiplatform services | Apps that run on several platforms may let users access content, subscriptions or features bought on another platform or the website, **provided those items are also available as in-app purchases in the app**. | This is the rule your model relies on. Every tier sold on the web that unlocks something in the app (Event Pass, Pro) must also be purchasable by IAP. Do not sell a web-only tier that unlocks app features. |
| 3.1.3(c) Enterprise | Only for apps sold directly to organizations. | Does not apply (consumer sales). |
| 3.1.3(f) Free stand-alone apps | A free companion to a paid web tool may skip IAP only for VoIP, cloud storage, email services or web hosting, with no purchasing or calls to action. | Does not apply. A "login only, no IAP" version is not an option for a seating-chart product. |
| 3.2.1 / 3.2.2 | Lists of acceptable and unacceptable business practices. 3.2.2(x): do not force users to rate, review or download other apps to access features. 3.2.1(iii): only approved rental content may expire. | Rate prompt must be optional and use the system API (also 5.6.1). |
| 4.10 | Do not charge for built-in OS capabilities (push, camera, iCloud). | Do not gate plain OS features (for example notifications) behind Pro as the sole benefit. |

**Paywall and metadata checklist for 3.1.2(c)** [Apple]
Sources: Schedule 2 section 3.8(b) of https://developer.apple.com/support/terms/apple-developer-program-license-agreement/ and https://developer.apple.com/app-store/subscriptions/ ("Clearly describing subscriptions").

On the subscription sign-up screen:
1. Subscription title (may equal the product name).
2. Length of the subscription period, and what is provided during it.
3. Full renewal price, clear and prominent, localized (use StoreKit `displayPrice`, never hard-coded). The amount actually billed must be the most prominent price element; per-month equivalents and savings must be visually subordinate.
4. If a free trial or intro offer exists: its length and the price charged afterwards.
5. A way for existing subscribers to sign in or restore purchases.
6. Links to **Privacy Policy** and **Terms of Use (EULA)** reachable in the app (the agreement says "accessible within" the app; putting them on the paywall itself is the safe reading).

In App Store Connect metadata:
7. Privacy Policy URL in the Privacy Policy field (also 5.1.1(i)).
8. Terms of Use link: either a custom EULA in the EULA field, or, if you rely on Apple's standard EULA, a link to it in the App Description. The current reviewer template asks for a functional Terms of Use link and a functional Privacy Policy link both in the app and in the metadata [3P: Apple Developer Forums thread 813493, Jan 2026].

### Design

| # | Requires | What this app must do |
|---|---|---|
| 4.0 | Simple, refined, easy to use; apps that degrade can be removed. Apple's account-deletion FAQ adds that sending users to the default browser to sign in or register is poor UX under Guideline 4. | Sign-in and sign-up stay native. |
| 4.1 Copycats | Original idea; no impersonation; no other developer's icon, brand or product name in your icon or name (4.1(c)). | Unique name and icon; no competitor brand names anywhere. |
| 4.2 Minimum functionality | More than a repackaged website; useful, app-like. 4.2.3(i) works without another app; 4.2.6 template-generated apps rejected. | Native SwiftUI editor, floor plan, QR lookup: fine. Avoid web views for core flows. |
| 4.3 Spam | (a) no multiple bundle IDs of the same app; (b) no apps indistinguishable from what is widely available; listed saturated categories do not include event planning. | One app only. In notes, one sentence on what makes it distinct (floor-plan canvas, AI import, guest QR lookup). |
| 4.5.4 | Push must not be required and not used for marketing without in-app opt-in. | Only if you send push. |
| 4.8 Login services | If a third-party or social login is used for the primary account, an equivalent privacy-preserving login must also be offered. Not required when the app exclusively uses the company's own account system. | Email + password only: 4.8 does not apply. If Google sign-in is ever added, Sign in with Apple (or equivalent) becomes mandatory. |

### Legal

| # | Requires | What this app must do |
|---|---|---|
| 5.1.1(i) | Privacy policy link in App Store Connect and easily reachable in the app. It must say what is collected, how, all uses, confirm third parties give equal protection, and explain retention, deletion and how to revoke consent. | **A live privacy policy page is a hard prerequisite.** Name Supabase, PostHog, Resend, Stripe (web), Apple, and the AI processor chain (Vercel AI Gateway and OpenAI) as recipients. |
| 5.1.1(ii) | Consent for collecting user or usage data; paid features may not depend on granting access; easy way to withdraw consent; purpose strings must clearly and completely describe the use. | Purpose string for every protected resource actually used (camera for QR scanning, photos if not using the picker). One full sentence naming the feature. Localize if the app is localized. Offer an analytics opt-out in settings [Judgment]. |
| 5.1.1(iii) | Data minimization; prefer the out-of-process picker or share sheet over full Photos or Contacts access. | Use PhotosPicker and the document picker for floor-plan images and guest files; then no photo-library permission is needed. |
| 5.1.1(iv) | Respect permission choices; offer alternatives when declined. | If camera is denied, allow manual table lookup or code entry. |
| 5.1.1(v) | No forced login unless the app has significant account-based features; **account creation requires in-app account deletion**; no unnecessary personal info. | Accounts are justified (cloud data, collaboration). The guest "Find Your Table" path should work without creating an account. Deletion: see section 3. |
| 5.1.1(vii) | SFSafariViewController must be visible and not used for hidden tracking. | Standard use only. |
| 5.1.1(viii) | No compiling personal info from sources other than the user without consent. | Guest names are entered by the user: fine. |
| 5.1.1(ix) | Regulated fields must be submitted by the legal entity. | Not a regulated field. Submit under the LLC's organization account anyway (5.6.2 accuracy). |
| 5.1.1(x) | May request basic contact info only if optional and not a condition for features. | Do not require phone numbers or addresses beyond email sign-in. |
| 5.1.2(i) | No use, transmission or sharing of personal data without permission; **clearly disclose where personal data is shared with third parties, including third-party AI, and obtain explicit permission first**; ATT required for tracking; cannot require enabling push, location or tracking to use the app. | **AI guest-list and floor-plan import:** before the first upload, show a consent screen that says the pasted list or file (guest names, possibly children's names and contact details) is sent to a third-party AI provider, names the provider, and has an explicit Allow action. Nothing may be sent before consent. Keep the on-device parser as the declined path. Mirror this in the privacy policy and in App Privacy labels. No IDFA and no cross-app tracking means no ATT prompt. |
| 5.1.2(ii)-(iii) | No repurposing data without consent; no covert profiling. | PostHog events only for product analytics. |
| 5.1.3 Health | Health and research data rules. | Not applicable. Do not store dietary or accessibility notes in a way described as health data; mention them in the privacy policy if collected [Judgment]. |
| 5.1.4 Kids | Care with children's data (COPPA, GDPR); apps for kids avoid third-party analytics; non-Kids-category apps may not imply a child audience in metadata. | App is for adults planning events. Children appear only as guest names typed by an adult. Do not use "for kids" wording. Note that children's names go through the AI consent above. |
| 5.6 Code of conduct | Respectful dealings with Apple and customers; no manipulation, tricking users into purchases, or charging for undelivered features. 5.6.1 use Apple's review-prompt API only. 5.6.2 developer identity must be accurate. 5.6.4 quality signals (refunds, complaints) count. | Use `requestReview`; no custom star dialogs. Company name, address and contact must match the LLC. |

### New or notable: AI, age, foldables

- **AI [Apple]:** 5.1.2(i) (third-party AI consent), 1.2 (AI content creation apps count as UGC apps; this app does not generate content for public sharing), 4.7 (chatbots; not applicable). Apple's "Provide information for a complete review" page asks you to list external services in review notes, and names AI services, authentication services and payment processors as examples. https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review
- **Age ratings and age assurance [Apple]:** answer the new questionnaire items. State age-assurance laws (Texas, Utah, Louisiana) put obligations on developers directly; Apple provides the Declared Age Range API and says App Review did not change. As a Texas company distributing in Texas, ask counsel whether SB 2420 requires you to call the API. Not an App Review gate as far as Apple's pages say.
- **Foldable iPhone Duo [Apple]:** all apps run on it. Built with iOS 26 SDK or earlier: letterboxed in the centre. iOS 27 SDK: resizes to most of the inner display. **iOS 27.1 SDK or later: uses the full display and tab bars and toolbars become vertical**, so layouts must be tested. Apple's three steps: run the Xcode "app resizability" skill, remove `UIScreen.main`, orientation-based and idiom-based layout logic and fixed device sizes, then test in the iPhone Duo simulator (Xcode 27.1+), the resizable simulator and iPhone Mirroring. https://developer.apple.com/iphone-duo/prepare/
  No Apple page says reviewers test on a Duo. I could not verify that they do.
- **EU trader status [Apple, headline only]:** a Feb 2025 news item says apps without trader status are removed from the EU App Store. For worldwide distribution, complete the DSA trader declaration in App Store Connect (it publishes a business address, phone and email). I read only the headline today, not the full item.

---

## 2. Payments: where things stand on 2026-11-27

### United States storefront

- **[Apple]** Guideline 3.1.1(a) as read today: entitlements are not required for buttons, external links or other calls to action in US storefront apps. 3.1.3 and 3.1.3(a) carry the same US carve-out. Schedule 2 section 3.11 of the license agreement repeats it. The US carve-out was added May 1, 2025 (news id 9txfddzf).
- **[Apple]** The old US entitlement support page (`/support/storekit-external-entitlement-us/`) now redirects to the generic support page; there is no US "payment options" page. So there are no published Apple design or disclosure requirements for US links today beyond the guideline text.
- **[3P, via Apple's own FY2026 Form 10-K on sec.gov, read through a summarizer]** Timeline: 2021 injunction; **Apr 30, 2025** contempt order barring any commission or fee on purchases made outside the app and barring restrictions on how developers steer; **Dec 11, 2025** Ninth Circuit upheld the injunction in part, allowed Apple to require parity in size, form and placement between IAP options and external links, held Apple may charge **some** commission on link-out purchases, and remanded; **May 21, 2026** Apple petitioned the Supreme Court; **Jun 30, 2026** cert granted, limited to the legal standard for civil contempt. The 10-K's risk factors say Apple is currently under an injunction that bars it from charging commissions or fees on purchases made through external links in US iOS and iPadOS apps.
  https://www.sec.gov/Archives/edgar/data/0000320193/000032019326000026/aapl-20260926.htm
- **[3P]** A stay was denied by Justice Kagan in May 2026 (TNW, Jun 30, 2026). On remand Judge Gonzalez Rogers refused to pause the rate proceeding on Aug 11, 2026 (Courthouse News). Apple proposed a tiered commission of **up to 15%** on US link-out purchases in Aug 2026 (9to5Mac, MacObserver). Supreme Court oral argument is set for **Jan 11, 2027**; it will not decide the commission amount; the district court proceeding on what commission, if any, Apple may charge is still open (9to5Mac, Nov 25, 2026).
  - https://thenextweb.com/news/supreme-court-apple-epic-contempt-app-store-commission
  - https://www.courthousenews.com/apples-fight-over-commissions-for-linked-out-app-store-purchases-continues-in-federal-court/
  - https://9to5mac.com/2026/08/13/apple-proposes-commissions-of-up-to-15-for-off-app-store-purchases-in-the-us/
  - https://9to5mac.com/2026/11/25/major-developers-legal-experts-and-32-states-back-epic-in-apples-scotus-appeal/
  - https://www.fenwick.com/insights/publications/ninth-circuit-largely-upholds-ruling-in-epic-v-apple
- **Net for the US today:** links, buttons and calls to action to web checkout are allowed without an entitlement, and Apple currently collects **no commission** on them. A commission (Apple asked for up to 15%) can be switched on once the district court approves a rate. **Not verified:** whether the court has ruled on the rate after the Nov 25 report; I found no report of a ruling.

### European Union

- **[Apple]** https://developer.apple.com/support/apps-in-the-eu/ and https://developer.apple.com/support/payment-options-on-the-app-store-in-the-eu/
- Unified terms since **Oct 1, 2026** (license agreement Attachment 14). The old Alternative Terms Addendum and the EU External Purchase Link addendum are retired. The Core Technology Fee (per install) is replaced by a **Core Technology Commission of 5%**, which applies only to apps distributed **outside** the App Store. Initial Acquisition Fee and the old Store Services Fee are gone.
- App Store in the EU: IAP commission **26%** standard, **15%** for Small Business Program and for subscriptions after year one. Alternative payment processing inside the app: **20% / 10%**. Out-of-app offers with an actionable link: store services commission **15% / 10%** on sales within 7 days of the tap.
- Alternative payments may now sit alongside IAP. Requirements: the StoreKit External Purchases or Offers entitlement, the `ExternalPurchaseCustomLink` API with Apple's disclosure sheet, IAP shown at the same time and at least as prominently, monthly transaction reports to Apple, own tax handling, child-safety parental gates, and the chosen payment combination must be kept for 12 months. The product page may not carry information about buying by an alternative method.
- Apple states that EU apps under 3.1.3(b) must offer IAP and/or in-app alternative payment processing as an option.

### Japan (MSCA), Brazil (CADE agreement)

- **[Apple]** https://developer.apple.com/support/app-distribution-in-japan/ and https://developer.apple.com/support/app-distribution-in-brazil/
- Both: IAP commission **21%** standard or **10%** (Small Business Program, subscriptions after year one) plus a separate **5%** Apple payment processing fee when IAP is used. Out-of-app offers with a link: **15% / 10%** on sales within 7 days. Apps on alternative marketplaces: 5% CTC. IAP must be offered alongside any alternative; disclosure sheets and child-safety rules apply; entitlement needed.

### South Korea

- **[Apple]** https://developer.apple.com/support/storekit-external-entitlement-kr/ : third-party in-app payment only through the StoreKit External Purchase Entitlement, a **separate Korea-only binary**, approved payment providers, **26%** commission. I saw no 2026 change on that page.

### United Kingdom

- **[3P, gov.uk and CMA documents via search summaries]** Apple's commitments on app review fairness took effect Apr 1, 2026. Steering was handled separately: the CMA consulted on conduct requirements that would allow steering, with responses due Jul 28, 2026 and a decision expected later in 2026. I could not confirm a final decision. Today the UK storefront follows the default rule: no external purchase links without an entitlement.
  https://www.gov.uk/cma-cases/sms-investigation-into-apples-mobile-ecosystem

### Everywhere else

- **[Apple]** Default 3.1.1(a) rule: app and metadata may not include buttons, links or calls to action to non-IAP purchasing. China 25%/12% and Taiwan 26% are commission changes only.

### Recommendation [Judgment]

**Yes: "IAP only inside the app, honor web purchases under 3.1.3(b), no external purchase links" is still the lowest-rejection-risk path for a first worldwide submission.** Reasons:

1. It is the one configuration that is compliant in all 175 storefronts with a single binary and needs no entitlement, disclosure sheet, transaction reporting or storefront gating.
2. With the Small Business Program (15% on IAP in most storefronts; from general knowledge, not re-read today) the saving from EU, Japan or Brazil link-outs is small once you add your own payment fees, tax collection and monthly reporting, and the EU option locks you in for 12 months.
3. 3.1.3(b) is satisfied as long as every web-sold tier is also sold by IAP in the app.

**What the app may say to users who already pay on the web** [Judgment, based on the 3.1.3 wording]:

- Allowed everywhere: show plan status neutrally, for example "Pro, active. Purchased on the web." and "Billing for this plan is managed where you bought it." This describes an existing entitlement and does not push a purchase method.
- Avoid outside the US: tappable links to a web billing or pricing page, the checkout URL as text, "upgrade on our website", "cheaper on the web", or any price comparison. If a "Manage account" web page is opened from the app, that page should not show buy or upgrade buttons when reached from the iOS app, or the link should be limited to non-purchase functions (password, email, invoices).
- Allowed everywhere: emails to your user base about web purchasing (3.1.3 says so).
- Keep App Store metadata free of web pricing or web checkout mentions in every storefront.

**US-only link to web checkout: permitted now, no entitlement, currently no commission.** Is it worth it on the first submission? **[Judgment] No, add it in a later update.** Reasons: it must be gated on the StoreKit storefront (`Storefront.current`, country code USA) because the same binary ships everywhere and a link visible in another storefront is a 3.1.1 rejection; it adds a second purchase path the reviewer must understand on a first review; the Ninth Circuit allows Apple to require parity of size, form and placement with the IAP option; and a commission of up to 15% may be imposed after the remand, possibly with reporting duties. If you add it later, explain the storefront gate in review notes and keep IAP at least as prominent.

---

## 3. Account deletion in detail

**[Apple]** https://developer.apple.com/support/offering-account-deletion-in-your-app/ (same content as https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion). The Human Interface Guidelines "Managing accounts" page is JavaScript-rendered and I could not read it.

Required flow:
1. **Easy to find**, normally in account settings.
2. Must delete the **whole account record and associated personal data** that you are not legally required to keep. Offering only deactivate or disable is insufficient (extra options may sit beside full deletion).
3. The user must be able to **initiate** deletion inside the app. **Finishing on a website is acceptable** only if the app links **directly** to the exact page where deletion completes. Outside highly regulated industries you may not require a phone call, email, chat or other support flow.
4. Confirmation and re-authentication steps are fine (for example a code sent to the account's email), but the flow must not be unnecessarily difficult.
5. Deletion need not be instant. If it takes time, say how long and confirm when done.
6. Tell the user what happens to billing, and what data is retained for legal reasons, if any.
7. Content the user shared with others must be deleted too. For this app that means events the user owns and what collaborators and guests could see from them [the mapping to events is Judgment].
8. Must be available to all users in all regions, not only where GDPR or CCPA applies.
9. Auto-created or guest accounts also need deletion.

Active auto-renewable subscription (Apple-billed):
- Deleting the account does **not** cancel an Apple subscription. Tell the user that billing continues through Apple and ask them to cancel first.
- Check status with App Store Server Notifications or the Subscription Status API so the warning only shows when relevant.
- Offer the manage-subscriptions sheet (`showManageSubscriptions`) or the link https://apps.apple.com/account/subscriptions/ .
- Optionally offer a refund request (`beginRefundRequest`) or Apple's support link.
- You may offer to schedule deletion for when the subscription expires, **as long as immediate deletion is also offered**.

**[Judgment]** For Stripe-billed Pro subscribers you control billing, so cancel the Stripe subscription server-side as part of deletion and say so on the confirmation screen. Unused Event Passes: warn that they are forfeited. The reviewer will try deletion with the demo account, so give a second throwaway account for that or state in notes that the demo account can be re-seeded.

---

## 4. Most frequent first-submission rejection causes (2025 to 2026), ranked

How this ranking was built: Apple publishes only one hard figure, that **over 40% of unresolved issues relate to Guideline 2.1** [Apple, https://developer.apple.com/distribute/app-review/ ]. Apple's page also lists its own "common issues": crashes and bugs, broken links, placeholder content, incomplete information (demo account), privacy policy issues, unclear data access requests, inaccurate screenshots, substandard UI, web clippings, repeated similar apps, copycats, misleading users, not enough lasting value, wrong submitting entity. Everything below that is ordered by how often it appeared in the developer reports I read **[3P]**, weighted toward subscription apps with accounts. The order after item 1 is my synthesis, not Apple data.

Not verified: **Reddit could not be fetched** from this environment (the tool is blocked from reddit.com and search returned no Reddit threads), so there are no first-hand Reddit sources here. Forum and blog reports are self-reported by developers.

| Rank | Cause | Guideline | Evidence | Prevention for this app |
|---|---|---|---|---|
| 1 | Reviewer cannot get in or the app misbehaves: demo login fails, backend returns errors, a button does nothing on the reviewer's device, placeholder content, dead links | 2.1(a) | [Apple] 40% figure and common-issues list. [3P] forum threads 814977, 838929, 815079 | Dedicated non-expiring demo account verified against **production** the day you submit; no email-verification or 2FA step for it (or put the code in notes); keep staging and prod parity; open every URL in the listing and the app. |
| 2 | IAP products not reviewable: products not attached to the version, "Missing Metadata" state, reviewer sees an empty paywall or a purchase error, Paid Apps Agreement not active | 2.1(b) | [Apple] The first consumable and the first auto-renewable subscription must each be submitted **with a new app version**, with the subscription group, in the same draft submission. Paid IAPs do not work in review until the Paid Apps Agreement is in effect. Fetch products via StoreKit before showing them. https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase and https://developer.apple.com/help/app-review/before-submitting-for-review/configure-in-app-purchases . [3P] RevenueCat community 6179, 7433 | Confirm Paid Apps Agreement, tax and banking show Active. Each product "Ready to Submit" with localization, price and review screenshot. Add the Event Pass consumable(s), the Pro subscription **and its group** to the same submission as the build. Test the full purchase in sandbox on a clean install. Paywall must show a readable error and retry if products fail to load. |
| 3 | Subscription disclosure: missing functional Terms of Use (EULA) or Privacy Policy link in the app or in metadata; billed price not the most prominent; period or title missing | 3.1.2(c) | [Apple] Schedule 2 section 3.8(b); subscriptions page. [3P] forum thread 813493 (Jan 2026); ezscreenshots post (May 2026) reports two rejections until the EULA link was in both the description and the app | Follow the eight-point checklist in section 1. Put both links on the paywall and in settings. Put the Terms link in the description (or a custom EULA in the EULA field). |
| 4 | Review notes too thin, triggering a "2.1 Information Needed" business-model questionnaire (who uses paid content, where can it be bought, is content bought outside the app) | 2.1 / 2.3.1(a) | [Apple] complete-review page lists what notes must contain. [3P] forum threads 841786, 843007 | Notes should state: purpose and audience; business model (Event Pass consumable, Pro subscription, both by IAP); that web purchases are honored under 3.1.3(b) and why a web payer sees no paywall; where each IAP appears step by step; demo credentials (one free account to see the paywall, plus per Apple's page a demo account with an **expired subscription**); external services (Supabase, PostHog, Resend, AI provider); devices and OS versions tested; no regional differences; a sample guest QR code. Answer any questionnaire by replying in App Store Connect, not by uploading a new build. |
| 5 | Purchases or purchase references outside IAP: web checkout links, "subscribe on our website", prices for web plans, content unlocked that cannot be bought in the app | 3.1.1 / 3.1.3 | [Apple] guideline text. [3P] several rejection guides and forum reports | No web purchase links or wording in the binary or metadata for v1. Make sure every web tier has an IAP equivalent. Check the web pages the app opens (account management, help) for buy buttons. |
| 6 | Metadata: screenshots not showing the app in use or not matching the build; description does not say what requires purchase; prices or competitor names in name, subtitle or keywords; other platforms mentioned | 2.3.3, 2.3.2, 2.3.7, 2.3.10 | [Apple] 2.3.3 help page (majority rule). [3P] forum threads 837748, 748862; your own prior 2.3.2 note | Real captures from the submitted build at required sizes, majority in-use; add a line in the description naming what needs Event Pass or Pro; no prices or "free" in subtitle or screenshots; no Android or competitor names. |
| 7 | Privacy: vague purpose strings, permission asked at launch, missing or unreachable privacy policy, privacy labels that do not match what the binary sends, third-party AI sharing without consent | 5.1.1(i)-(iii), 5.1.2(i) | [Apple] purpose-strings help page and guideline text. [3P] blogs report 5.1.2 rejections where data reached the AI provider before consent, or labels said "no third-party sharing" while the app called an AI API | One-sentence purpose strings naming the feature; request camera only when the scanner opens; live privacy policy URL; App Privacy labels cover PostHog analytics, account email, user content (guest lists), purchases; AI consent screen before first upload; privacy manifest already present per your build 8 notes. |
| 8 | Account deletion missing, hard to find, mail-to-support only, or only deactivates; forced sign-up without need | 5.1.1(v) | [Apple] account deletion page. [3P] forum threads 852083, 835254 | In-app deletion in account settings, server-side, with subscription handling from section 3. Guest lookup without an account. |
| 9 | iPad problems on an iPhone app: reviewers commonly test on iPad (reports name iPad Air 11-inch M3) and reject for unresponsive buttons or broken layout | 2.1(a), 2.4.1, 4.0 | [Apple] "Test your app on compatible devices": iPhone apps can be downloaded and run on iPad regardless of supported destinations. [3P] forum threads 815079, 781735, 820096 | Run the whole first-run path on an iPad simulator and a real iPad if possible: sign-up, sign-in, paywall and purchase sheet, floor plan gestures, deletion. Your earlier login dead-tap rejection is exactly this class of bug. List tested devices in notes. |
| 10 | Spam or minimum functionality: looks like a template, a web wrapper, or one of many similar apps | 4.3, 4.2 | [Apple] June 2026 rewrite of 4.3. [3P] many 4.3 forum threads in 2026; MacRumors Jun 9, 2026 | Single bundle ID, original design, native features. Low risk for this app. |
| 11 | iPhone Duo layout | 2.1(a), 4.0 | **No rejection reports found.** One unanswered Apple forum question (thread 851106, Oct 2026) asks whether broken Duo layouts will be rejected under 2.1(a). | If you build with the iOS 27.1 SDK or later, test folded and unfolded in the Duo simulator (vertical tab bar). Duo screenshots are optional now and required from April 2027. |

Third-party statistics I did not verify on Apple's own transparency page: 2025 totals of about 9.1 million submissions and 2.09 million rejections (about 23%), with Performance (2.1 and 2.3) the largest category [3P: blakecrosley.com, Oct 2026].

---

## 5. Things I could not verify

1. Whether the district court has set a US link-out commission since the Nov 25, 2026 report. Latest reports say the question is still open and Apple charges nothing.
2. Whether App Review actually tests on iPhone Duo hardware, and which SDK condition triggers the April 2027 Duo screenshot requirement (two Apple pages word it differently).
3. Reddit content of any kind (fetch blocked).
4. The final outcome of the UK CMA steering consultation.
5. Whether 1.2 is applied to private collaborator sharing. Apple's text does not address it.
6. Apple's Human Interface Guidelines "Managing accounts" page (could not be rendered).
7. Apple's 10-K and the news articles were read through a summarizing fetch tool, not as raw text; dates and holdings are consistent across four independent sources.
8. The EU trader-status requirement and Small Business Program rates outside the EU, Japan and Brazil tables were not re-read today.
9. Whether PostHog session replay is enabled in this app (I did not inspect the code); 2.5.14 matters only if it is.

## 6. Source list

Apple (read directly):
- https://developer.apple.com/app-store/review/guidelines/
- https://developer.apple.com/news/ (items: 92th7e5i, vvzx6cul, a233fmpw, d75yllv4, ey6d8onl, 9txfddzf, gmws0jgp, dhwadr2x, kkphp5qo, yxkh08us, tlur8uvi, sg176nne, f5zj08ey, k1mtkt1k, ueeok6yw)
- https://developer.apple.com/support/offering-account-deletion-in-your-app/
- https://developer.apple.com/help/app-review/guideline-reference/5-1-1-purpose-strings
- https://developer.apple.com/help/app-review/guideline-reference/2-3-3-screenshots
- https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review
- https://developer.apple.com/help/app-review/before-submitting-for-review/configure-in-app-purchases
- https://developer.apple.com/help/app-review/before-submitting-for-review/test-compatible-devices
- https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase
- https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications
- https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/
- https://developer.apple.com/distribute/app-review/
- https://developer.apple.com/app-store/subscriptions/
- https://developer.apple.com/support/terms/apple-developer-program-license-agreement/ (Schedule 2 sections 3.2, 3.8, 3.11)
- https://developer.apple.com/support/apps-in-the-eu/
- https://developer.apple.com/support/payment-options-on-the-app-store-in-the-eu/
- https://developer.apple.com/support/app-distribution-in-japan/
- https://developer.apple.com/support/app-distribution-in-brazil/
- https://developer.apple.com/support/storekit-external-entitlement-kr/
- https://developer.apple.com/support/age-assurance
- https://developer.apple.com/iphone-duo/prepare/

Third party:
- https://www.sec.gov/Archives/edgar/data/0000320193/000032019326000026/aapl-20260926.htm (Apple FY2026 10-K)
- https://thenextweb.com/news/supreme-court-apple-epic-contempt-app-store-commission
- https://www.courthousenews.com/apples-fight-over-commissions-for-linked-out-app-store-purchases-continues-in-federal-court/
- https://9to5mac.com/2026/08/13/apple-proposes-commissions-of-up-to-15-for-off-app-store-purchases-in-the-us/
- https://9to5mac.com/2026/11/25/major-developers-legal-experts-and-32-states-back-epic-in-apples-scotus-appeal/
- https://www.fenwick.com/insights/publications/ninth-circuit-largely-upholds-ruling-in-epic-v-apple
- https://www.gov.uk/cma-cases/sms-investigation-into-apples-mobile-ecosystem
- https://macrumors.com/2026/06/09/app-store-guidelines-low-quality-apps/
- https://developer.apple.com/forums/thread/813493 (3.1.2 links), /815079 and /781735 (iPad), /851106 (iPhone Duo question), /841786 and /843007 (2.1 information needed), /852083 and /835254 (account deletion), /814977 and /838929 (demo login)
- https://ezscreenshots.com/blog/apple-rejection-reasons (May 2026)
- https://www.revenuecat.com/blog/growth/the-ultimate-guide-to-app-store-rejections
- https://community.revenuecat.com/general-questions-7/apple-store-rejection-guideline-2-1-performance-app-completeness-6179
- https://blakecrosley.com/blog/app-review-what-reviewers-look-for-2026 (Oct 2026)
