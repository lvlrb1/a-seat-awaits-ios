# Pre-review audit

Against the App Store Review Guidelines as last updated October 16, 2026. Paths are relative to `A Seat Awaits/`. "Verified" says how the claim was checked, so you can tell what was observed from what was read in code.

## Guideline by guideline

| Guideline | How the app complies | Evidence | Verified |
|---|---|---|---|
| 1.2 User-generated content | No public content, no chat. Sharing is by emailed invitation to named collaborators, and the guest lookup page shows only a name, group and table | `Features/Seating/EventCollaboratorsView.swift`, `Features/Seating/QRCodeView.swift` | Read in code |
| 2.1(a) Completeness: crashes, dead ends | No crash in any tested flow. Loading, empty, offline and error states exist for the dashboard and workspace | Simulator runs on five devices; `EventListView.loadFailedState`, `OfflineBanner` | Run |
| 2.1(a) Placeholder content | None. Scan found no "coming soon", lorem, TODO or test strings in user-facing text | grep over the source | Scan |
| 2.1(b) In-app purchases complete and visible | Six consumable Event Passes and the Pro subscription load from StoreKit; the paywall has retry, partial-catalog and pending states | `Features/Account/PaywallView.swift`, `Services/SubscriptionStore.swift` | Code and unit tests. **Not purchased in sandbox in this pass** |
| 2.1 Demo account | Credentials and a populated account must be supplied | [demo-account/seed-demo-event.sql](demo-account/seed-demo-event.sql) | Seeded on production 2026-11-27 and read back with the account's own permissions. Sign-in itself not re-tested |
| 2.3 Accurate metadata | Listing text drafted to match the build; each paid feature is labeled as paid | [05-app-store-listing.md](05-app-store-listing.md) | Drafted |
| 2.3.10 Other platforms | No mention of Android, other stores or "on the web" purchasing | grep over the source: only neutral "billed through our website" status text for existing web subscribers | Scan |
| 2.3.14 No prices in creative assets | Screenshots show no prices | [screenshots/](screenshots/) | Viewed |
| 2.5.1 Public APIs only | SwiftUI, StoreKit 2, URLSession, Core Image, PDFKit. The Duo fold API is public (iOS 27.1) and availability-checked | `Features/Seating/EventDetailView.swift` (`activeFold`) | Builds without private symbols |
| 2.5.14 No recording without consent | PostHog session replay, tap autocapture and screen swizzling are off; analytics need opt-in | `Services/Analytics.swift` | Read in code |
| 2.5.19 No hidden features | The only launch hook is debug-only and absent from the Release binary | `Services/DebugLaunch.swift` (`#if DEBUG`); `strings` on the Release binary finds none of its keys | Checked on a Release build |
| 3.1.1 In-app purchase | Event Passes and Pro are sold only through StoreKit. Passes never expire. Restore Purchases is on the paywall | `PaywallView.swift` | Read in code |
| 3.1.1 No steering | No link, button or copy sends anyone to web checkout. Web subscribers see a neutral, non-tappable notice | `PaywallView.webBillingNotice`, `Models/AccountModels.swift` (`AccountLinks` has no billing URL) | Read in code |
| 3.1.2(a) Subscription value | Pro is an ongoing service (up to 100 events, 1,000 guests each, collaboration) | Paywall copy | Read in code |
| 3.1.2(c) Paywall disclosures | Title, length, price, renewal terms, Terms of Use and Privacy Policy links, Restore | `PaywallView.footer` | Read in code |
| 3.1.3(b) Multiplatform | Purchases made on the website are honored, and every tier sold there is also sold in the app | `Models/PassProducts.swift`, `Models/AppleProducts.swift` vs. the web pricing page | Compared |
| 4.0 Design | System navigation, tab bar, sheets, menus, haptics; adapts to every current iPhone, the Duo and iPad | Screenshots; `Models/WorkspaceLayout.swift` | Run |
| 4.2 Minimum functionality | Fully native. Floor-plan canvas with gestures, on-device PDF and QR generation, StoreKit, drag and drop, share sheet | Source tree: no `WKWebView` | Scan |
| 4.3 Spam | Single-purpose original app | n/a | n/a |
| 4.8 Login services | Email and password only, so Sign in with Apple is not required | `Features/Auth/OnboardingView.swift` | Read in code |
| 5.1.1(i) Privacy policy | Linked in the app (paywall, Account, AI permission sheet) and in metadata | `AccountLinks.privacyPolicy` = https://aseatawaits.com/privacy.pdf (returns a PDF dated 2026-11-23 that covers the iOS app and App Store billing) | Fetched by the web inventory pass |
| 5.1.1(ii) Consent and withdrawal | Analytics need opt-in; AI import needs permission; both can be turned off in Account, Data & Privacy | `Features/Account/AccountDataPrivacyView.swift` | Built; unit-tested storage |
| 5.1.1(iii) Data minimization | No contacts, location, camera, microphone or tracking permission is requested, and nothing is read from the photo library: files and photos come through system pickers. One add-only string exists so "Save Image" in the QR share sheet cannot crash | The built Info.plist has a single purpose string, `NSPhotoLibraryAddUsageDescription` | Read build output |
| 5.1.1(v) Account deletion | In-app, typed confirmation, deletes the account and its data, warns about active subscriptions | `Features/Account/DeleteAccountView.swift`, `supabase/functions/account-delete` | Read in code |
| 5.1.2(i) Third-party AI | Permission sheet names the data, the recipients (OpenAI and Anthropic through Vercel AI Gateway) and the purpose before anything is sent | `Features/Seating/AIConsentSheet.swift`, `Services/AIDataConsent.swift` | Built; unit-tested |
| 5.1.2 Tracking | No tracking, no IDFA, no ad SDK, so no App Tracking Transparency prompt | `PrivacyInfo.xcprivacy` (`NSPrivacyTracking` false) | Read in code |
| 5.1.4 Kids | Not directed at children | n/a | n/a |
| Privacy manifest | UserDefaults (CA92.1); collected types: email, name, user ID, contacts, other user content, photos, purchase history, product interaction | `PrivacyInfo.xcprivacy` | plutil lint passes |
| Export compliance | HTTPS only | `Config/Info.plist` (`ITSAppUsesNonExemptEncryption` false) | Read build output |

## Final checks

| Check | Result |
|---|---|
| Crashes | None seen across iPhone 17e, 18 Pro, 18 Pro Max, iPad Pro 13" and iPhone Duo (closed, open, half open) |
| Debug menus | None. `DebugLaunch` is `#if DEBUG` and absent from Release |
| Test data in the binary | None. The sample wedding is server-provisioned |
| Placeholder text | None found |
| Broken links | In-app links: privacy.pdf, terms.pdf, /help, App Store manage-subscriptions. The first three were live when the site was read |
| Other platforms | No references |
| Compiler warnings | Zero in app code (the three that existed are fixed) |
| Tests | 252 passing |

## Remaining review risks

| Risk | Likelihood | Why | What to do |
|---|---|---|---|
| Demo account sign-in fails or the data is changed before review | Low | The account is seeded and verified at the data level; the password was not re-tested, and a reviewer or tester could delete the event | Sign in once before submitting. The seed can be re-run safely |
| In-app purchases unavailable to the reviewer | Medium | Depends on the Paid Apps Agreement being active and all eight products riding with the submission (this caused the July rejection) | Confirm in App Store Connect before submitting |
| Reviewer asks how web subscribers are handled | Low to medium | 2.5.19 and 3.1.3(b) | Covered in the review notes |
| Privacy and Terms links are PDFs | Low | Apple does not forbid it, but an HTML page is the safer form | Optional: publish HTML versions |
| "LIVE" badge on the floor plan | Low | It names the editor; there is no live connection on iOS | Consider renaming it to the editor's name only |
| Sandbox purchase not re-tested in this pass | Low to medium | No sandbox account or device was available | Buy each product once on TestFlight before submitting |
| Texas age-assurance law | Not a review risk | Apple does not enforce it in review | Ask counsel |
| iPad screenshot shows the Dev build's name in the status bar | Low | Captured from the development build | Recapture from a Release build, or crop |
