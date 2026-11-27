# Platform and App Store changes that affect this app

Researched 2026-11-27 from Apple's live pages and the local iOS 27.2 SDK. This is the short version; the full notes, with what was verified versus inferred, are in [research/](research/).

## App Store Review Guidelines (last updated October 16, 2026)

Source: https://developer.apple.com/app-store/review/guidelines/ and https://developer.apple.com/news/

| Guideline | What it means here | Affected the app? |
|---|---|---|
| 5.1.2(i), added Nov 2025 | Disclose where personal data is shared with third-party AI and get explicit permission first | **Yes.** AI import had no permission step. Added |
| 5.1.1(ii), 5.1.2 | Consent for data collection; a way to withdraw it | **Yes.** Analytics had no opt-out and ignored the web consent. Fixed |
| 2.5.14 | Recording user activity needs explicit consent | Session replay and tap autocapture are now explicitly off |
| 2.5.19, added Oct 2026 | No hidden or undocumented features | Review notes now explain why web payers see no paywall. The debug launch hook is compiled out of Release |
| 3.1.1, 3.1.2 | Digital goods through in-app purchase; subscription paywall must show title, length, price, and Terms and Privacy links, and offer Restore | Already compliant. Verified in `PaywallView` |
| 3.1.3(b) | Access bought elsewhere may be honored only if the same items are also sold in the app by IAP | Already compliant: every tier sold on the web is sold in the app |
| 4.2 | Must be more than a repackaged website | Not a risk: fully native, with more on-device capability than the site |
| 4.8 | Sign in with Apple is required only when another third-party login is offered | Not required: email and password only |
| 5.1.1(v) | In-app account deletion | Already present |
| 2.3.14, added Oct 2026 | No prices in screenshots or other creative assets | Screenshots contain no prices |
| 1.2 | User-generated content rules | Low risk: collaboration is by invitation, no public content or chat |

**Payments today.** In the US storefront, links to web checkout are currently allowed without an entitlement and without commission (Epic v. Apple injunction; the Ninth Circuit has said Apple may charge once a rate is set, and Apple proposed up to 15% in August 2026). The EU, Japan and Brazil allow link-outs only with an entitlement, a disclosure sheet and a commission. Elsewhere they are not allowed. **Decision: in-app purchase only, no external links, worldwide.** It is the only arrangement that is compliant in every storefront and it removes a whole class of review questions on a first submission. A US-only checkout link is a reasonable later experiment.

**Account deletion** (https://developer.apple.com/support/offering-account-deletion-in-your-app/): must start in the app, delete the account rather than deactivate it, and tell subscribers that billing continues until they cancel. The app does all three.

## Submission requirements

Sources: https://developer.apple.com/news/upcoming-requirements/ , https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/

| Item | Requirement | Status |
|---|---|---|
| Xcode and SDK | Xcode 26 and the iOS 26 SDK today. iOS 27 SDK from April 2027 | Built with Xcode 27.2 and the iOS 27.2 SDK |
| Screenshots | iPhone 6.3" (1206 x 2622) or 6.9" (1320 x 2868), iPad 13" (2064 x 2752). iPhone Duo slots: outer 1398 x 2034, inner 2007 x 2853. Duo screenshots become required in April 2027 for apps built with the 27.1 SDK or later | All five sizes captured |
| App icon | 1024 x 1024. A single PNG is still accepted; a layered Icon Composer icon is optional | Single PNG in place |
| Age rating | New questionnaire (4+, 9+, 13+, 16+, 18+). New questions on shared location and dating must be answered by January 12, 2027 | Answers prepared: 4+ |
| Export compliance | HTTPS only qualifies for the exemption | `ITSAppUsesNonExemptEncryption = NO` already set |
| Privacy manifest | Required-reason APIs and collected data types | Updated. PostHog ships its own manifest and is not on Apple's signature-required SDK list |
| Scene lifecycle | Mandatory with the iOS 27 SDK | Satisfied by the SwiftUI lifecycle |
| Age assurance (Texas SB 2420, in effect since June 4, 2026) | Apple says developers "must check the age" through the Declared Age Range API for users in Texas, Utah and Louisiana. App Review does not enforce it | **Not implemented.** A legal question for you, not a review gate |

## iPhone Duo

Sources: https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo , https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo , Tech Talks 111461 to 111466, and the SDK's own interfaces. Confirmed on the simulator.

| Fact | Consequence for the app |
|---|---|
| Outer display 466 x 678 pt, compact width. Inner display 951 x 669 pt opened flat, regular width and height | Layout decisions use size class and available size, never a device check |
| Folding keeps the same scene and changes its size and traits | State must live above anything that changes with size. The workspace now keeps both panes alive |
| The system stands toolbars and tab bars on a side edge on the outer display and on the inner display in landscape | Safe areas are asymmetric. Header bands were stopping short of the bar; toolbar items need both a symbol and a title |
| The fold is reported as a "division" reserved region, active only when partly folded (`GeometryProxy.reservedRegions(kind:)`, iOS 27.1) | The workspace splits exactly on the fold |
| Apple: do not use hinge angle for layout | The app does not read the hinge at all |
| Apps built with the 27.1 SDK or later fill the inner display; older builds are letterboxed | The app fills it |
| There is intentionally no API to ask "inner or outer display" | None used |
| Duo support is not a review requirement, but the simulator and Duo screenshot slots exist | Supported and tested anyway |

One surprise from the simulator worth knowing: on the Duo the launch showed a white frame before the app's plum splash. The launch screen now uses the brand color.

## Current iPhone sizes (points)

| Device | Size | Width class |
|---|---|---|
| iPhone 17e | 390 x 844 | Compact |
| iPhone 17, 17 Pro, 18 Pro | 402 x 874 | Compact |
| iPhone Air | 420 x 912 | Compact |
| iPhone 17 Pro Max, 18 Pro Max | 440 x 956 | Compact |
| iPhone Duo outer | 466 x 678 | Compact |
| iPhone Duo inner | 951 x 669 (flat, landscape) | Regular |

## Human Interface Guidelines

Liquid Glass remains the system design language in iOS 27 and the compatibility opt-out is ignored. The app already uses the system tab bar, navigation bars, sheets and menus, so it picks the new look up for free. Accessibility targets from the HIG: 44 pt touch targets, 4.5:1 contrast for body text, text enlargeable to 200% for the "Larger Text" App Store label. The app caps Dynamic Type at the first accessibility size (about 165%), so **do not declare the Larger Text accessibility label** until that cap is raised.

## Common first-submission rejections, and where this app stands

| Cause | Status |
|---|---|
| Demo account does not work or shows nothing | **Open.** The production demo account has no events. Seed script ready |
| In-app purchases not attached to the submission, or Paid Apps Agreement inactive | Yours to confirm in App Store Connect |
| Subscription paywall missing terms, privacy or price | Compliant |
| Thin review notes | Notes drafted in [07-app-review-notes.md](07-app-review-notes.md) |
| References to web purchasing | None in the binary. Metadata drafted without any |
| Missing AI or data consent | Fixed |
| iPad bugs in an iPhone-first app | iPad checked on the 13" simulator |
