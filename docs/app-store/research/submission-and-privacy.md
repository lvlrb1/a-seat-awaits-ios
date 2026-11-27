# App Store submission research for "A Seat Awaits"

Researched 2026-11-27 from live pages (Apple developer site, apple.com, GitHub, BIS). Local facts come from Xcode 27.2 (27B52) on this Mac and from read-only inspection of the worktree. Nothing in the project was edited.

Legend: **[V]** verified on the cited live page today. **[L]** verified locally (Xcode simulator profiles or repo). **[I]** inference or interpretation, not stated verbatim by Apple. **[U]** could not verify.

Correction applied from coordinator: the app embeds the official PostHog iOS SDK via SPM (not a hand-written HTTP client). Package.resolved pins `posthog-ios` **3.98.2** [L].

---

## 0. Things that need action (found while researching)

1. **Third-party AI consent (guideline 5.1.2(i))** [V rule, L app]. Rule: "You must clearly disclose where personal data will be shared with third parties, including with third-party AI, and obtain explicit permission before doing so." Guest lists (other people's names, emails, phones) and floor plan images go to an LLM through Vercel AI Gateway. The strings in `Features/Seating/ImportGuestsView.swift` and `ImportFloorPlanView.swift` say "AI import" but I found no disclosure naming a third-party AI provider and no explicit consent step. This is the highest review risk I found.
2. **Dynamic Type cap vs. "Larger Text" label** [V criteria, L app]. `Theme/ScaledFont.swift` caps at `.accessibility1` (Body 28 pt = 165% of the 17 pt default). Apple's Larger Text criterion is "at least 200%" (AX3 = 40 pt = 235%). Do not declare Larger Text in the Accessibility Nutrition Labels unless the cap is raised to AX3 or higher.
3. **iPhone Duo screenshots from April 2027** [V]. The app builds with the iOS 27.2 SDK, so it is in the "iOS 27.1 SDK or later" group that must supply Duo screenshots starting April 2027. With the 27.1+ SDK, bars also go vertical on the Duo outer display, so layouts need a pass in the Duo simulator.
4. **Age rating questionnaire deadline** [V]. New descriptors (Shared Location, Dating and Relationships) appeared November 16, 2026 and must be answered by **January 12, 2027**, and on the next update submission.
5. **Privacy label and manifest gaps** [L, I]. The app's `PrivacyInfo.xcprivacy` declares Email, Name, User ID, Other User Content, Product Interaction, Crash Data. Likely missing: Purchase History, Photos or Videos (floor plan image upload), Coarse Location (PostHog GeoIP is on by default), and arguably Contacts and Device ID. See section 6.
6. **Stale comment and no analytics opt-out** [L]. `Features/Account/AccountDataPrivacyView.swift` lines 10 to 11 say the app "ships no analytics or crash-reporting SDK". That is no longer true. Guideline 5.1.1(ii) asks for consent for usage data collection and "an easily accessible and understandable way to withdraw consent"; PostHog exposes `optOut()` / `optIn()`.
7. **Legal links are PDFs** [L]. `AccountLinks.privacyPolicy` = `https://aseatawaits.com/privacy.pdf`, `termsOfService` = `.../terms.pdf`. Apple does not state a format rule (section 10), but HTML pages are the safer choice.
8. **EULA minimum age** [V rule]. "If your EULA has minimum age requirements above the calculated rating, you must override to a rating that meets them." Check `terms.pdf` for a minimum age clause (13+ or 18+) and set the age rating override to match.
9. **PostHog major version** [V]. `posthog-ios` 4.0.0 shipped 2026-11-20 (latest 4.1.1, 2026-11-26). The "up to next major from 3.0.0" rule keeps the app on 3.98.2, the last 3.x. No submission requirement forces 4.x.

---

## 1. Submission requirements (Xcode / SDK)

Sources:
- https://developer.apple.com/news/upcoming-requirements/ (read 2026-11-27)
- https://developer.apple.com/app-store/submitting/ (read 2026-11-27)
- https://developer.apple.com/news/ (items dated Feb 3, Sep 9, Oct 5, Nov 2, 2026)
- https://developer.apple.com/news/releases/ and https://developer.apple.com/support/xcode/

**In force today** [V]:
- Since April 28, 2026: "Apps uploaded to App Store Connect must be built with Xcode 26 or later using an SDK for iOS 26, iPadOS 26, tvOS 26, visionOS 26, or watchOS 26."
- Since September 9, 2026: "iOS and iPadOS apps uploaded to App Store Connect must target iOS 13 or later."
- Since May 1, 2024: approved reasons for required-reason APIs must be in the privacy manifest or the upload is not accepted.
- Since January 31, 2026: updated age rating questions must be answered.

**Announced upcoming** [V]:
- "Starting April 2027, apps and games uploaded to App Store Connect need to meet the following minimum requirements": "iOS and iPadOS apps must be built with the iOS & iPadOS 27 SDK or later, and target iOS 15 or later". No day in April is given yet. (The Sep 9 news item states the SDK rule without the "target iOS 15" clause; the Submitting page has both.)
- Starting April 2027: iPhone Duo screenshots required (see section 2).
- By January 12, 2027: new age rating descriptors answered (section 4).

**Tooling status** [V]: Xcode 27.2 (27B52) released October 29, 2026; it "includes Swift 6.4 and SDKs for iOS 27.2 ..." and "requires a Mac running macOS Tahoe 26.6 or later". Xcode 27.3 beta 2 is dated November 16, 2026. iOS 27.2.1 shipped November 9, 2026. Xcode 27.x supports deployment targets iOS 15 to 27. The app (Xcode 27.2, iOS 27.2 SDK, deployment target 18.0) already meets the April 2027 rule.

Note: the iOS & iPadOS 27.2 release notes page still contains beta-era wording ("not included in this beta"), but the Releases page shows 27.2 as shipped.

---

## 2. Screenshots and app previews

Source: https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/ (read 2026-11-27, raw page text)
Source: https://developer.apple.com/help/app-store-connect/reference/app-preview-specifications/

General [V]: 1 to 10 screenshots per device size; `.jpeg`, `.jpg`, `.png`; "Images can't include alpha channels or transparencies."

**Required sizes, verbatim** [V]:
- "iPhone: At least one screenshot for iPhone with Dynamic Island (medium display)."
- "iPad (if your app supports iPadOS): At least one screenshot for iPad 13-inch display."
- The Face ID (large) row also says: "Required if app runs on iPhone and screenshots for iPhone with Dynamic Island (large display) aren't provided". The page is slightly inconsistent between its summary and its table. Safe plan: upload both a large and a medium Dynamic Island set.

### iPhone accepted sizes (portrait; landscape is the transpose)

| Display class | Devices | Pixels | Status |
|---|---|---|---|
| iPhone Duo, outer display | iPhone Duo | 1398 x 2034 | "Starting in April 2027, screenshots will be required for any app using the iOS 27.1 SDK or later." Adds a "made for iPhone Duo" badge |
| iPhone Duo, inner display | iPhone Duo | 2007 x 2853 | Same as above |
| Dynamic Island (large) | Air, 18 Pro Max, 17 Pro Max, 16 Pro Max, 16 Plus, 15 Pro Max, 15 Plus, 14 Pro Max | 1260 x 2736, 1290 x 2796, 1320 x 2868 | If absent, scaled from Face ID (large) |
| Face ID (large) | 14 Plus, 13/12/11 Pro Max, 11, XS Max, XR | 1284 x 2778, 1242 x 2688 | Required if no Dynamic Island (large) set |
| Dynamic Island (medium) | 18 Pro, 17 Pro, 17, 16 Pro, 16, 15 Pro, 15, 14 Pro | 1179 x 2556, 1206 x 2622 | Named as the required iPhone size |
| Face ID (medium) | 17e, 16e, 14, 13/12 family, 11 Pro, XS, X | 1170 x 2532, 1125 x 2436, 1080 x 2340 | Optional, scaled from Dynamic Island (medium) |
| Home Button (large) | 8/7/6S/6 Plus | 1242 x 2208 | Optional, scaled |
| Home Button (medium) | SE 3/2, 8, 7, 6S, 6 | 750 x 1334 | Optional, scaled |
| Home Button 4" and 3.5" | SE 1, 5 family, 4S, 4 | 640 x 1136 / 640 x 1096; 640 x 960 / 640 x 920 | Optional, scaled |

With deployment target iOS 18, Home Button classes other than SE 2/3 are irrelevant.

### iPad accepted sizes

| Class | Pixels (portrait) | Status |
|---|---|---|
| 13" (iPad Pro M5/M4 and earlier 12.9" gens, iPad Air M4/M3/M2) | 2064 x 2752, 2048 x 2732 | "Required if app runs on iPad" |
| 12.9" (iPad Pro 2nd gen) | 2048 x 2732 | Optional, scaled from 13" |
| 11" (iPad Pro, Air, iPad A16/10th gen, mini A20 Pro/A17 Pro/6th gen) | 1488 x 2266, 1512 x 2316, 1668 x 2420, 1668 x 2388, 1640 x 2360 | Optional, scaled from 13" |
| 10.5" | 1668 x 2224 | Optional |
| 9.7" | 1536 x 2048, 768 x 1024 (and no-status-bar variants) | Optional |

**iPhone Duo** [V]: yes, there are two dedicated slots (outer 1398 x 2034, inner 2007 x 2853). The Oct 5, 2026 news post words the rule more broadly: "Starting April 2027, any apps or games submitted will need to include screenshots for iPhone Duo." The spec page limits it to apps "using the iOS 27.1 SDK or later". Either way this app is covered.

Recommended upload set for this app: iPhone 1320 x 2868, iPhone 1206 x 2622, iPad 2064 x 2752, Duo 1398 x 2034 and 2007 x 2853.

### App previews, brief [V]
- Up to 3 per device size and language; 15 to 30 seconds; max 500 MB; max 30 fps.
- H.264 (.mov, .m4v, .mp4; up to High Profile Level 4.0, 10 to 12 Mbps) or ProRes 422 HQ (.mov). Stereo audio, 44.1 or 48 kHz.
- iPhone with Face ID / Dynamic Island classes and iPhone Duo: 886 x 1920 (portrait) or 1920 x 886. The Duo uses the standard iPhone preview size, not its native resolution.
- iPad 13", 11", 10.5": 1200 x 1600 or 1600 x 1200.
- iOS previews can be portrait or landscape.

Also new [V]: optional "product page header" and "search result" creative assets, an Asset Library and a product page preview tool in App Store Connect (news, Oct 5, 2026). New guideline 2.3.14 covers creative assets (Oct 16, 2026).

---

## 3. App icon

Sources:
- https://developer.apple.com/design/human-interface-guidelines/app-icons (change log: October 28, 2026 "Added guidance for app icon format options")
- https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer
- https://developer.apple.com/documentation/xcode/configuring-your-app-icon
- Xcode 27 release notes, Icon Composer section

Findings [V]:
- Canvas: iOS, iPadOS, macOS layout size 1024 x 1024 px, square, unmasked (the system applies the corner mask). Color spaces: sRGB, Gray Gamma 2.2, Display P3.
- Appearances on iOS: "Default, dark, clear light, clear dark, tinted light, tinted dark". "You can design app icon variants for every appearance variant, and the system automatically generates variants you don't provide."
- **Two accepted formats**: "you can provide icons in one of two formats: nonlayered bitmap images (such as PNG) or layered Icon Composer files." So a legacy single-PNG `AppIcon` asset catalog entry is still accepted. With a bitmap, "the system attempts to segment your icon, isolating the foreground elements from the background to create an icon with two layers" and applies Liquid Glass only to large simple foreground shapes.
- Icon Composer `.icon` file: one multilayer file for iOS, iPadOS, macOS, watchOS and the App Store. "If you add an Icon Composer file to your Xcode project, it replaces any existing icon asset catalog." For earlier OS versions, "Xcode automatically generates app icon images at build time for those releases from the Icon Composer file." If you want the old icon on old releases, keep the asset catalog instead.
- Asset catalog route: a single 1024 x 1024 image can generate all sizes; dark variant should have a transparent background, tinted variant is grayscale.
- Icon Composer 2.0 (Xcode 27) "supports a new sharper rendering mode for upcoming 2027 operating systems with support for refractivity, outside specular, and deeper shadows", with a toggle to preview both design generations.
- Background layer, if imported, must be "full-bleed and opaque". Prefer SVG layers.

Not verified on a live page [U]: the "no alpha channel in the 1024 px App Store icon" rule. I did not find that sentence on the pages above (the screenshot page states the no-alpha rule for screenshots only). It has long been enforced at upload validation, so keep the default icon opaque.

Local state [L]: the project uses `Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` (single PNG, no `.icon` file). Acceptable, but the system will auto-segment it for Liquid Glass, dark, clear and tinted looks. An Icon Composer file gives control.

---

## 4. Age rating and age assurance

Sources:
- https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions
- https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/
- App Store Connect API `AgeRatingDeclaration.Attributes` (https://developer.apple.com/documentation/appstoreconnectapi/ageratingdeclaration/attributes-data.dictionary), used as the authoritative field list
- News: July 9, 2026 (social media questions); November 2, 2026 (new descriptors)
- https://developer.apple.com/support/age-assurance
- News: Nov 4, 2025; Dec 23, 2025; Feb 24, 2026; June 3, 2026

Tiers [V]: 4+, 9+, 13+, 16+, 18+, Unrated.

### Every question, with the answer for this app

Frequency questions take None / Infrequent / Frequent. The others are Yes / No.

| Section | Item | Type | Answer | Why |
|---|---|---|---|---|
| In-App Controls | Parental Controls | Yes/No | No | No parental tools in the app |
| In-App Controls | Age Assurance | Yes/No | No | Only Yes if the app calls the Declared Age Range API or verifies age. Change to Yes if you add it |
| Capabilities | Unrestricted Web Access | Yes/No | No | No embedded browser |
| Capabilities | User-Generated Content | Yes/No | No [I] | Defined as "the broad distribution of content created by users". Invitation-only collaboration on a private guest list is not broad distribution |
| Capabilities | Social Media | Yes/No | No | No feed or discovery surface |
| Capabilities | Social Media Disabled for Users Under 13 | Yes/No | No / not applicable | Only relevant if Social Media is Yes |
| Capabilities | Messaging and Chat | Yes/No | No | No user-to-user communication. Invitation emails are not chat |
| Capabilities | Shared Location | Yes/No | No | New November 16, 2026 |
| Capabilities | Advertising | Yes/No | No | No ads |
| Mature Themes | Profanity or Crude Humor | Frequency | None | |
| Mature Themes | Horror/Fear Themes | Frequency | None | |
| Mature Themes | Alcohol, Tobacco, or Drug Use or References | Frequency | None | |
| Mature Themes | Dating and Relationships | Yes/No | No | New November 16, 2026. Covers dating/matching and romantic virtual companions. A wedding planner is neither |
| Medical or Wellness | Medical or Treatment Information | Frequency | None | |
| Medical or Wellness | Health or Wellness Topics | Yes/No | No | |
| Sexuality or Nudity | Mature or Suggestive Themes | Frequency | None | |
| Sexuality or Nudity | Sexual Content or Nudity | Frequency | None | |
| Sexuality or Nudity | Graphic Sexual Content and Nudity | Frequency | None | |
| Violence | Cartoon or Fantasy Violence | Frequency | None | |
| Violence | Realistic Violence | Frequency | None | |
| Violence | Prolonged Graphic or Sadistic Realistic Violence | Frequency | None | |
| Violence | Guns or Other Weapons | Frequency | None | |
| Chance-Based | Gambling | Yes/No | No | |
| Chance-Based | Simulated Gambling | Frequency | None | |
| Chance-Based | Contests | Frequency | None | |
| Chance-Based | Loot Boxes | Yes/No | No | |
| Additional | Age Categories and Override | Choice | Not Applicable | Not "Made for Kids". Use "Override to Higher Age Rating" only if the EULA sets a higher minimum age |
| Additional | Age Suitability URL | Optional URL | Leave blank | |

Result: **4+** [I, from the published tier table].

**AI chatbots / assistants** [V negative]: neither the definitions page nor the API schema has a separate AI chatbot or AI assistant question today. The only AI-like item is the "virtual companion" clause inside Dating and Relationships. The AI import feature (a parser, not a conversational assistant) triggers nothing. I could not find current Apple text that asks developers to count AI assistant output toward content frequency [U].

Deadlines [V]: social media questions required for submissions since September 2026. Shared Location and Dating and Relationships "must" be declared "when submitting an app update or making changes", and "All apps must have these declarations completed by January 12, 2027."

### Age assurance laws and the Declared Age Range API

Timeline as published by Apple [V]:
- Texas SB2420: planned for January 1, 2026; paused December 23, 2025 after a district court injunction; **in effect since June 4, 2026** after the injunction was lifted ("new Apple Accounts in Texas are now subject to the law"). Covers age assurance and parental consent for minors under 18 for downloads, In-App Purchases and "significant changes". Age categories: under 13, 13 to 15, 16 to 17, over 18.
- Utah: new Apple Accounts as of May 6, 2026. Louisiana: as of July 1, 2026.
- Also Brazil, Australia, Singapore (18+ download blocking since February 24, 2026).

What Apple says a developer must do [V]:
- "developers are responsible for their own age restrictions. In certain regions, where legally required, Apple uses age assurance methods to confirm an Apple Account holder's age and shares age categories with you through the Declared Age Range API. In those regions, you must check the age of the people using your app."
- Even an 18+ app must do so "In regions where legally required".
- Significant changes: you decide what is significant (consult counsel). Use `AgeRangeService.requiredRegulatoryFeatures`, `showSignificantUpdateAcknowledgement(in:updateDescription:)` / `SignificantUpdateAction`, and PermissionKit `SignificantAppUpdateTopic`. "Until the parent provides consent, the child must be prevented from accessing the significant update."
- Texas treats an age rating change as a significant change. A StoreKit age rating property lets the app detect it.
- Consent revocation: Apple blocks launch; handle the `RESCIND_CONSENT` App Store Server Notification.
- Build requirement: iOS 26.2 SDK or later with Xcode 26.2 or later (met). Entitlement `com.apple.developer.declared-age-range` (Declared Age Range capability). On iOS 26.5 and later the API returns a single `confirmed` value instead of the method used.
- "Are there any changes to the App Review process related to my app's age assurance obligations? No".
- Sandbox testing is available from iOS 26.2.

In App Store Connect: nothing new beyond keeping the age rating accurate, plus answering "Age Assurance: Yes" if the app implements it. Optionally configure App Store Server Notifications to receive `RESCIND_CONSENT`.

In code today [L]: the app has no `DeclaredAgeRange` / `AgeRangeService` usage.

Interpretation [I]: the obligation follows where users are (new Apple Accounts in Texas, Utah, Louisiana), not where the developer is based, so being a Texas company does not change it. Apple's position is that developers must check age in those regions regardless of rating, but App Review does not enforce it. Whether a 4+ adult-oriented planning app must add the API call, and what to do with the result (for example, a wedding planner with accounts and purchases used by a 16 or 17 year old), is a legal question. Apple says "consult your legal counsel". The lowest-effort compliant path is to call the API once after sign-in on iOS 26.2+, store nothing but the category, and gate purchases or use as counsel advises.

---

## 5. Export compliance

Sources:
- https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations
- https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption
- https://developer.apple.com/help/app-store-connect/reference/export-compliance-documentation-for-encryption/
- https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/
- https://www.bis.gov/learn-support/encryption-controls/annual-self-classification

Findings [V]:
- "Typically, the use of encryption that's built into the operating system, for example, when your app makes HTTPS connections using URLSession, is exempt from export documentation upload requirements".
- Reference table: "Your app uses encryption limited to that within the Apple operating system" means "No documentation required in App Store Connect."
- Set `ITSAppUsesNonExemptEncryption` to `NO` when the app, "including any third-party libraries it links against", uses no encryption or only exempt encryption. Without the key, App Store Connect asks the questionnaire on every upload.
- The app already has the key set to false in `Config/Info.plist` [L]. PostHog also only uses URLSession HTTPS (plus gzip), so the answer holds with the SDK linked [I].
- France: a French declaration is needed only for standard algorithms not provided by the OS, or proprietary ones. Not applicable.

Annual self-classification report:
- Apple [V]: "If your app uses exempt forms of encryption, you might alternatively be required to submit a year-end self-classification report to the U.S. government."
- BIS [V]: the report "is a requirement for items exported under License Exception ENC - 740.17(b)(1)", due "no later than February 1 of the following year", not needed if a CCATS exists.
- [U] I could not open the eCFR text of 15 CFR 740.17(e)(3) (the site blocked automated access). Law firm summaries of the March 29, 2021 BIS rule say it removed the report for most mass-market items, leaving it for certain mass-market components and their executable software. The common reading is that an app whose only cryptography is OS-provided TLS for its own data, and whose primary function is not security or communications, has no annual report to file. Treat that as unverified and confirm with export counsel if it matters.

---

## 6. Privacy

### 6a. Privacy manifest rules and required-reason APIs

Sources:
- https://developer.apple.com/documentation/bundleresources/privacy-manifest-files
- https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api
- https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype

Rules [V]:
- File name must be `PrivacyInfo.xcprivacy`, in the target's resources. Top-level keys: `NSPrivacyTracking`, `NSPrivacyTrackingDomains`, `NSPrivacyCollectedDataTypes`, `NSPrivacyAccessedAPITypes`.
- "Starting May 1, 2024, apps that don't describe their use of required reason API in their privacy manifest file aren't accepted by App Store Connect."
- App code reasons go in the app's manifest; SDK code reasons go in the SDK's own manifest. An SDK "can't rely on the privacy manifest files for apps that link the third-party SDK".
- Declared reasons must match actual use; derived data may not be used for tracking. Fingerprinting is never allowed.

The five categories and all approved reasons [V]:

| Category | APIs | Reason codes |
|---|---|---|
| `NSPrivacyAccessedAPICategoryUserDefaults` | `UserDefaults` | **CA92.1** app-only data. **1C8F.1** same App Group. **C56D.1** SDK wrapper only. **AC6B.1** MDM managed config keys |
| `NSPrivacyAccessedAPICategoryFileTimestamp` | `creationDate`, `modificationDate`, `fileModificationDate`, `contentModificationDateKey`, `creationDateKey`, `stat`, `fstat`, `lstat`, `getattrlist` family | **DDA9.1** display to the user, not sent off device. **C617.1** files in the app container, app group or CloudKit container. **3B52.1** files the user granted access to, such as via a document picker. **0A2A.1** SDK wrapper only |
| `NSPrivacyAccessedAPICategorySystemBootTime` | `systemUptime`, `mach_absolute_time()` | **35F9.1** measure elapsed time between in-app events or timers (elapsed time may be sent). **8FFB.1** absolute timestamps of in-app events. **3D61.1** optional user-submitted bug report |
| `NSPrivacyAccessedAPICategoryDiskSpace` | `volumeAvailableCapacity*Key`, `volumeTotalCapacityKey`, `systemFreeSize`, `systemSize`, `statfs`, `statvfs` family | **85F4.1** display to the user. **E174.1** check for enough space to write or delete when low, with user-observable behavior. **7D9E.1** optional bug report. **B728.1** health research apps |
| `NSPrivacyAccessedAPICategoryActiveKeyboards` | `activeInputModes` | **3EC4.1** custom keyboard apps. **54BD.1** customize UI for active keyboards |

For this app [L]: app code uses only UserDefaults / `@AppStorage`, no app group, so **CA92.1** is correct and already declared. I found no file timestamp, boot time, disk space or keyboard API use in app code. If the file importer code ever reads modification dates of a picked file, add FileTimestamp **3B52.1**. Keychain is not a required-reason API.

### 6b. Third-party SDK list and PostHog

Source: https://developer.apple.com/support/third-party-SDK-requirements/ (read 2026-11-27)

- The list of "SDKs that require a privacy manifest and signature" has 86 entries (Abseil, AFNetworking, Alamofire, Firebase*, Flutter, Lottie, OneSignal*, RxSwift, SDWebImage, and so on). **PostHog is not on the list** [V]. So Apple does not mandate a manifest or signature for it. Signatures apply only to listed SDKs used as binary dependencies; the app uses PostHog as source via SPM.
- Even off the list, an SDK should ship a manifest if it uses required-reason APIs or collects data, and the app developer is "responsible for all code included in their apps".

PostHog iOS SDK facts (source: https://github.com/PostHog/posthog-ios, tag 3.98.2 and `main`, read 2026-11-27):
- Latest stable: **4.1.1** (2026-11-26). 4.0.0 released 2026-11-20 with many breaking changes (requires Xcode 26+, iOS 15+, SPM only, new capture endpoint). Last 3.x: **3.98.2** (2026-11-19), which is what the app resolves.
- It ships `PostHog/Resources/PrivacyInfo.xcprivacy` (identical in 3.98.2 and `main`):
  - Collected data: `ProductInteraction` and `OtherUsageData`, both Linked = false, Tracking = false, purpose Analytics.
  - Required-reason APIs: UserDefaults **CA92.1**, SystemBootTime **35F9.1**, FileTimestamp **C617.1**.
  - No `NSPrivacyTracking` key and no tracking domains.
- A vendored crash reporter (`vendor/PHPLCrashReporter`) ships its own manifest declaring `CrashData` and `OtherDiagnosticData` (unlinked, App Functionality). These will show in Xcode's privacy report even though crash capture is off.
- Defaults in 3.98.2 (`PostHogConfig.swift`):
  - `captureApplicationLifecycleEvents = true` (Application Installed / Updated / Opened / Backgrounded)
  - `captureScreenViews = true` with `enableSwizzling = true` (automatic `$screen` events; low value in SwiftUI, where names are hosting controllers)
  - `captureElementInteractions = false` (autocapture off)
  - `sessionReplay = false`
  - `surveys` on by default (`_surveys = true`)
  - `errorTrackingConfig.autoCapture = false` (no crash capture)
  - `personProfiles = .identifiedOnly`
  - `setDefaultPersonProperties = true`
  - `disableGeoIp = false` (server derives location from the request IP)
  - `optOut = false`
  - `preloadFeatureFlags = true`, `sendFeatureFlagEvent = true`
  - `capturePushNotificationSubscriptions = true`, `capturePushNotificationOpened = true`
- Properties attached to every event (`PostHogContext.swift`): `$app_name`, `$app_version`, `$app_build`, `$app_namespace`, `$device_manufacturer`, `$device_model`, `$device_name` (set to the model string, not the user's device name), `$device_type`, `$os_name`, `$os_version`, `$screen_width`, `$screen_height`, `$locale`, `$timezone`, `$network_wifi`, `$network_cellular`, `$is_emulator`, `$is_testflight`, `$is_sideloaded`, `$hinge_status`, `$lib`, `$lib_version`.
- Identity: anonymous distinct ID is a random UUID v7 stored in the app's own storage. No `identifierForVendor`, `ASIdentifierManager`, AdSupport or ATT references in the core files I read. PostHog's docs say the SDK has had no AdSupport reference since 1.2.0.
- The app's wrapper (`Services/Analytics.swift`) [L]: host `https://us.i.posthog.com`, sets lifecycle capture on, registers an `environment` super property, and calls `identify(user.id, userProperties: {email, name})`. So events are linked to an identified person with email and name, regardless of the SDK manifest saying unlinked. The app's own label and manifest must say Linked = Yes. (The app's manifest already does.)

Does anything count as tracking or need ATT? [I, applying Apple's definition] No. PostHog is first-party product analytics, does not combine data with other companies' data for advertising, and is not a data broker. No IDFA. Keep it that way: do not forward PostHog data to ad networks, and do not turn on any destination that shares identifiers with ad platforms.

### 6c. Privacy nutrition label

Source: https://developer.apple.com/app-store/app-privacy-details/ (read 2026-11-27)

Definitions [V]:
- **Collect**: "transmitting data off the device in a way that allows you and/or your third-party partners to access it for a period longer than what is necessary to service the transmitted request in real time."
- **Linked to you**: linked "to the user's identity (via their account, device, or other details)". Data is linked unless de-identified before collection and never re-linked. "'Personal Information' and 'Personal Data', as defined under relevant privacy laws, are considered linked to the user."
- **Tracking**: "linking data collected from your app about a particular end-user or device, such as a user ID, device ID, or profile, with Third-Party Data for targeted advertising or advertising measurement purposes, or sharing data collected from your app about a particular end-user or device with a data broker."
- **Optional disclosure** requires all of: not used for tracking; not used for advertising, marketing or other purposes; collection is infrequent, not part of primary functionality and optional; provided by the user in the app's interface with their name shown and an affirmative choice each time. Example given: "optional feedback forms or customer service requests".
- A second optional case, "Product Improvement Programs", requires an explicit opt-in with two clear choices, a setting to change it, and data **not linked to identity**. The app's PostHog use does not qualify because it calls `identify`.
- IP address: "Declare the relevant data types based on how you use IP address, such as precise location, coarse location, device ID, or diagnostics."
- Free-form fields: mark "Other User Content"; but "if you ask a user to input a specific data type into a text field, such as their name or email, or if you have a feature that enables users to upload a particular media type, such as photos or videos, then you'll need to disclose the specific type of data."
- Data sent only to service a request and immediately discarded is not "collected".
- Payment info handled by Apple (StoreKit) is not collected by you.

Recommended answers (Tracking = No for every row):

| Data type | Collected | Linked | Purposes | Notes |
|---|---|---|---|---|
| Contact Info: Email Address | Yes | Yes | App Functionality, Analytics | Analytics because email is sent to PostHog by `identify`. Add "Developer's Advertising or Marketing" only if marketing email is sent |
| Contact Info: Name | Yes | Yes | App Functionality, Analytics | Sent to PostHog as a person property |
| Identifiers: User ID | Yes | Yes | App Functionality, Analytics | Supabase user ID is the PostHog distinct ID |
| Identifiers: Device ID | Recommended Yes [I] | Yes | Analytics | PostHog's persistent anonymous install ID. Not IDFA or IDFV, and PostHog's manifest does not declare it. Conservative to include |
| Contacts | Recommended Yes [I] | Yes | App Functionality | Guests' names, emails and phone numbers. Apple has no "other people's contact info" type. "Contact Info" types describe the user. "Contacts" ("a list of contacts in the user's phone, address book, or social graph") is the closest specific type. Apple gives no explicit ruling |
| User Content: Other User Content | Yes | Yes | App Functionality | Seating charts, events, tables, guest list files, notes |
| User Content: Photos or Videos | Yes | Yes | App Functionality | Floor plan images the user uploads. Skip only if images are discarded right after parsing by you and by every processor |
| User Content: Customer Support | No, if support is only a `mailto:` link | | | Email sent from the user's mail app is not collected by the app. An in-app support form would need this row (or meet optional disclosure) |
| Purchases: Purchase History | Yes | Yes | App Functionality | Edge functions store StoreKit transactions and entitlements per account. Payment card data is not collected |
| Usage Data: Product Interaction | Yes | Yes | Analytics | PostHog lifecycle, screen and custom events |
| Usage Data: Other Usage Data | Optional Yes | Yes | Analytics | Matches PostHog's own manifest; covers device and app context properties |
| Location: Coarse Location | Yes while GeoIP is on [I] | Yes | Analytics | PostHog derives city and country from IP by default. To avoid this row, set `config.disableGeoIp = true` and enable "Discard client IP data" in the PostHog project |
| Diagnostics: Crash Data | No | | | PostHog crash autocapture is off by default in 3.98.2. Declare only if `errorTrackingConfig.autoCapture` is enabled. The app's manifest currently lists it; harmless but inaccurate |
| Diagnostics: Other Diagnostic Data | Optional [I] | Yes | Analytics | Only if device model, OS and screen size are treated as diagnostics rather than usage data |
| Financial Info, Health, Sensitive Info, Precise Location, Browsing/Search History, Audio | No | | | If guest records hold dietary or accessibility notes, they remain Other User Content under Apple's free-form rule |

"Used to Track You": none. Privacy Policy URL is required; a Privacy Choices URL is optional.

Server-side LLM: sending guest files and images to Vercel AI Gateway and the model provider is "sharing with third parties". It does not add a label row (label rows describe data types, and those are covered above), but it must be in the privacy policy and it triggers 5.1.2(i) (section 6e).

Keep `PrivacyInfo.xcprivacy` `NSPrivacyCollectedDataTypes` consistent with the label. Suggested additions: `NSPrivacyCollectedDataTypePurchaseHistory`, `NSPrivacyCollectedDataTypePhotosorVideos`, `NSPrivacyCollectedDataTypeCoarseLocation` (if GeoIP stays on), optionally `NSPrivacyCollectedDataTypeContacts`, `NSPrivacyCollectedDataTypeDeviceID`, `NSPrivacyCollectedDataTypeOtherUsageData`.

### 6d. App Tracking Transparency

Source: https://developer.apple.com/app-store/user-privacy-and-data-use/ (read 2026-11-27)

- Prompt required [V]: "you need to receive the user's permission through the App Tracking Transparency (ATT) framework in order to track them or access their device's advertising identifier." Tracking means linking app data with other companies' data "for targeted advertising or advertising measurement purposes", or sharing with data brokers.
- Not required for first-party analytics. IDFV analytics across your own apps does not need ATT. Fingerprinting is prohibited regardless.
- New in iOS 27.2 [V]: an alternative expanded ATT prompt for the EU, mandatory in France, Germany, Italy, Poland and Romania, with yearly re-prompting allowed. Irrelevant unless the app tracks.
- **Conclusion for this app** [I]: no ATT prompt, no `NSUserTrackingUsageDescription`, `NSPrivacyTracking = false`. The app has no ATT code [L]. Do not add the prompt "just in case"; asking without tracking is itself a review problem.

### 6e. Third-party AI disclosure and consent

Source: https://developer.apple.com/app-store/review/guidelines/ ("Last Updated: October 16, 2026"); change announced November 13, 2025 at https://developer.apple.com/news/

- 5.1.2(i) [V]: "Unless otherwise permitted by law, you may not use, transmit, or share someone's personal data without first obtaining their permission. You must provide access to information about how and where the data will be used. You must clearly disclose where personal data will be shared with third parties, including with third-party AI, and obtain explicit permission before doing so."
- November 13, 2025 change note [V]: "5.1.2(i): Clarifies that you must clearly disclose where personal data will be shared with third parties, including with third-party AI, and obtain explicit permission before doing so."
- 5.1.1(i) [V]: the privacy policy must identify data collected and all uses, and confirm third parties (analytics tools, SDKs) give equal protection, and explain retention, deletion and how to revoke consent. A privacy policy link is required in App Store Connect metadata "and within the app in an easily accessible manner".
- 5.1.1(ii) [V]: consent for collecting user or usage data, and an easy way to withdraw it.
- 5.1.1(v) [V]: account creation requires in-app account deletion (already implemented per project memory).

What to build [I]: before the first AI import of guests or floor plans, show a consent screen that names the recipients (the AI gateway and the model provider), what is sent (the file or image, including guests' names and contact details), what it is used for, and retention, with Allow and Don't Allow. Remember the choice, offer a way to revoke it in Account > Data & Privacy, and fall back to the on-device parser when declined. Mention PostHog analytics in the same privacy area. Put the same facts in the privacy policy and in App Review notes.

---

## 7. iOS 27 / Xcode 27 SDK requirements for a SwiftUI-lifecycle app

Sources:
- https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes
- https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27_2-release-notes (there is no 27.1 release notes page; that URL returns 404)
- https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes, `xcode-27_1-release-notes`, `xcode-27_2-release-notes`
- https://developer.apple.com/documentation/uikit/transitioning-to-the-uikit-scene-based-life-cycle
- https://developer.apple.com/documentation/technotes/tn3187-migrating-to-the-uikit-scene-based-life-cycle
- https://developer.apple.com/documentation/bundleresources/information-property-list/uirequiresfullscreen
- https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility
- https://developer.apple.com/iphone-duo/prepare/

**UIScene lifecycle** [V]: "Beginning in iOS 27, iPadOS 27, Mac Catalyst 27, tvOS 27, and visionOS 27, apps built with the latest SDK must adopt the scene-based life cycle or they fail to launch." Migration is needed if `UIApplicationSceneManifest` is missing from Info.plist or has no configurations, or `application(_:configurationForConnecting:options:)` is not implemented.
- SwiftUI apps [I, L]: Apple's pages do not say in so many words that the SwiftUI `App` lifecycle satisfies this. It does in practice: `App` bodies are made of `Scene`s, and Xcode generates the scene manifest. This project sets `INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES`, has a plain `@main` `App`, and uses no `UIApplicationDelegateAdaptor`. Quick check: launch on iOS 27 and confirm the console has no "UIScene lifecycle" message. If an app delegate adaptor is ever added, do not put UI lifecycle logic in app delegate callbacks.

**Launch screen is now mandatory** [V]: "iOS and iPadOS apps built with the 27.0 SDK or later are required to include a launch screen. Your app's Info.plist must contain one of the following keys: UILaunchStoryboardName, UILaunchStoryboards, UILaunchScreen, or UILaunchScreens. Apps that don't include a launch screen are rejected". The project sets `INFOPLIST_KEY_UILaunchScreen_Generation = YES` [L], which satisfies it.

**`UIDesignRequiresCompatibility`** [V]: "The system ignores this key when you build for iOS 27 or later". The Liquid Glass opt-out is gone with the iOS 27 SDK. The app does not set it [L].

**`UIRequiresFullScreen`** [V]: deprecated as of iOS/iPadOS 26. "Opting out of iPad multitasking and dynamic resizing is deprecated." Replace with `UISceneSizeRestrictions` and `prefersInterfaceOrientationLocked`; `UIRequiresFullScreenIgnoredStartingWithVersion` exists for staged migration (TN3192). The app does not set it [L].

**`UISupportedInterfaceOrientations`** [V]:
- iOS 27 SDK on iPad: listing fewer than four orientations no longer makes the app non-resizable ("supported interface orientations should no longer be a condition for continuous resizability").
- iPhone-only apps on iPad and apps in iPhone Mirroring: orientations are honored until the user resizes the window, then ignored.
- iPhone Duo: "Hardcoded screen sizes, fixed orientations, and device assumptions can break layouts". Apple says not to use orientation for layout decisions.
- The app declares all four on iPad and portrait plus both landscapes on iPhone [L]. Fine.

**iPhone Duo behavior by SDK** [V]:
- iOS 26 SDK or earlier: app is letterboxed in the center of the inner display.
- iOS 27.0 SDK: fills most of the inner display but avoids the status bar edge.
- iOS 27.1 SDK or later: "Apps will extend to use the full display, with toolbars and tab bars appearing vertically below the status bar." "Before shipping an app build with the iOS 27.1 SDK, make sure your app's content adapts to the bars becoming vertical."
- Avoid `UIScreen.main`, device orientation checks, idiom checks and hard-coded device sizes. The app has no `UIScreen.main` or `userInterfaceIdiom` use in Swift sources [L].
- Xcode has an "app resizability" skill (`xcrun agent skills export`) that scans for these patterns.

**Other iOS 27 SDK behavior changes relevant to SwiftUI** [V]:
- `TabView` "enforces that its selection is set to a visible tab" and "might crash when its selection is set to a hidden or otherwise unavailable tab."
- New macro-based `@State`: an initial value at declaration plus assignment in `init` no longer compiles; composing `@State` with other wrappers is unsupported.
- `controlSize`, `buttonSizing`, `ButtonBorderShape` and related environment values are reset inside sheets and popovers.
- Selectable `Text` now uses system text selection and may add gestures.
- `toolbarMinimizationBehavior` replaces `toolbarMinimizeBehavior`.
- `.roundedBorder` / `.squareBorder` text field styles are soft-deprecated in favor of `.bordered`.
- `FileDocument` and `ReferenceFileDocument` are deprecated (use `Document`). Only relevant to `DocumentGroup` apps.
- `canOpenURL:` is deprecated.
- On Demand Resources are deprecated.
- iOS 27.1 and later: default `UIView` layout margins are zero (UIKit only).
- Presented view controllers inherit traits through the superview chain.

**New required Info.plist keys** [V]: only the launch screen key (already present). Scene manifest is required in effect. No other new mandatory key appears in the iOS 27, 27.2 or Xcode 27.x notes.

**Swift 6 / strict concurrency** [V negative]: Xcode 27 ships Swift 6.4. Nothing in the Xcode 27, 27.1 or 27.2 release notes or the submission pages requires Swift 6 language mode or strict concurrency for App Store submission. The project uses `SWIFT_VERSION = 5.0`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` [L], which is supported. Framework APIs are moving toward `@MainActor` and `@concurrent` annotations, so warnings may grow. PostHog 4.0 marks callbacks `@Sendable` "fixing a crash in Swift 6 apps"; that matters only if the app moves to Swift 6 mode or PostHog 4.

**Xcode 27.2 extras** [V]: new JSON project format `.xcproj` (optional); Device Hub replaces the Simulator window and supports iPhone Duo poses; known issue that VoiceOver and Accessibility Inspector "cannot convey screen content on an iPhone Duo within Device Hub".

---

## 8. iPhone screen sizes

Sources:
- Xcode 27.2 simulator device profiles on this Mac: `/Library/Developer/CoreSimulator/Profiles/DeviceTypes/<device>.simdevicetype/Contents/Resources/capabilities.plist` [L]
- Apple tech specs: https://www.apple.com/iphone-17/specs/, https://www.apple.com/iphone-17e/specs/, https://www.apple.com/iphone-air/specs/, https://www.apple.com/iphone-18-pro/specs/, https://www.apple.com/iphone-duo/specs/ [V]
- https://developer.apple.com/design/human-interface-guidelines/layout and https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo

Important: the HIG Layout page **no longer contains a device dimensions table**. Its change log shows iPhone 17 specifications were added September 9, 2025 and the page was "Updated ... to reflect current best practices" on September 9, 2026; the table is absent from the current page. Apple now points to Apple Design Resources for margins and safe areas.

| Device | Points (portrait) | Pixels | Scale | ppi | Dynamic Island | Display corner radius (sim profile) | Source |
|---|---|---|---|---|---|---|---|
| iPhone 17 (6.3") | 402 x 874 | 1206 x 2622 | 3x | 460 | Yes | 62 | [L] + apple.com [V] |
| iPhone 17e (6.1") | 390 x 844 | 1170 x 2532 | 3x | 460 | No (sensor housing notch) | 47.33 | [L] + apple.com [V] |
| iPhone 16e (6.1") | 390 x 844 | 1170 x 2532 | 3x | 460 | No (notch) | 47.33 | [L]; apple.com spec page no longer served |
| iPhone Air (6.5") | 420 x 912 | 1260 x 2736 | 3x | 460 | Yes | 62 | [L] + apple.com [V] |
| iPhone 17 Pro (6.3") | 402 x 874 | 1206 x 2622 | 3x | 460 | Yes | 62 | [L]; apple.com page no longer served |
| iPhone 17 Pro Max (6.9") | 440 x 956 | 1320 x 2868 | 3x | 460 | Yes | 62 | [L] |
| iPhone 18 Pro (6.3") | 402 x 874 | 1206 x 2622 | 3x | 460 | Yes | 62 | [L] + apple.com [V] |
| iPhone 18 Pro Max (6.9") | 440 x 956 | 1320 x 2868 | 3x | 460 | Yes | 62 | [L] + apple.com [V] |
| iPhone Duo, outer (5.4") | 466 x 678 | 1398 x 2034 | 3x | 460 | Yes (outer camera region "expands into the Dynamic Island for Live Activities") | 59 right corners, 8 left (hinge side) | [L] + apple.com [V] |
| iPhone Duo, inner (7.6" folding) | 669 x 951 | 2007 x 2853 rendered | 3x | 460 in the sim profile | No island on the inner display; inner camera is under the display and hidden until active | 55 | [L]; see note |

Duo notes:
- apple.com lists the inner panel as "1878-by-2670-pixel resolution at 430 ppi" [V], while the simulator profile and the App Store screenshot slot use 2007 x 2853 [L, V]. So the inner UI appears to render at 669 x 951 pt @3x and be downsampled to the physical panel [I]. Use 2007 x 2853 for screenshots and 669 x 951 pt as the full-screen layout size.
- With Split View multitasking on the inner display, and in partially folded poses, the app gets other sizes. Size classes: compact width on the outer display, regular width on the inner display (HIG) [V].
- On the outer display, and on the inner display in landscape, toolbars, tab bars and the status bar sit vertically on the side; inner portrait keeps horizontal bars [V].
- Reserved regions: outer camera (always), inner camera (only when active), fold (when partially open). APIs: `ReservedRegion`, `ArrangementView`, `toolbarVerticalEdge`, `toolbarVerticalBehavior(_:)`, `ToolbarItemVisibilityPriority`, `ToolbarOverflowMenu` [V].
- The simulator profile lists no iPhone 18 (non-Pro) or iPhone 18 Pro Max spec page separately; apple.com has no `/iphone-18/` page (404). The 2026 lineup on apple.com is 18 Pro, 18 Pro Max, Duo, with 17, 17e and Air continuing.

**Not confirmed** [U]:
- Safe-area insets for every device. Apple does not publish them on any page I could read, and they are not in the simulator profiles. Values widely quoted from measurement (unverified today): top 62 pt and bottom 34 pt in portrait for the 402 x 874 and 440 x 956 Dynamic Island devices; top 47 pt, bottom 34 pt for 390 x 844 notch devices; iPhone Air around 68 pt top. Duo insets unknown, and they change with pose because bars and the status bar move to the side. Measure in the Xcode 27.2 simulators with a `GeometryReader` or `safeAreaInsets` readout rather than hard-coding.
- Dynamic Island exact size and position in points. Not published by Apple on the pages read.
- iPhone 17 Pro and 17 Pro Max apple.com spec pages (redirected to a shopping page). Their sizes come from the simulator profiles only.

---

## 9. Human Interface Guidelines highlights

Sources (with change-log dates seen today):
- Materials: https://developer.apple.com/design/human-interface-guidelines/materials (Sep 9, 2025)
- Tab bars: .../tab-bars (June 8, 2026)
- Toolbars: .../toolbars (Dec 16, 2025)
- Sheets: .../sheets (March 24, 2026)
- Search fields: .../search-fields (June 8, 2026)
- Layout: .../layout (Sep 9, 2026)
- Accessibility: .../accessibility
- Buttons, Typography, Designing for iPhone Duo (new page Sep 9, 2026)
- Accessibility Nutrition Labels: https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels/ and the per-feature evaluation criteria pages

**Liquid Glass** [V]:
- It is "a distinct functional layer for controls and navigation elements" floating above content. "Don't use Liquid Glass in the content layer." Use standard materials (ultra-thin, thin, regular, thick) in the content layer.
- "Use Liquid Glass effects sparingly" on custom controls. Standard components get it automatically.
- Two variants: regular (default; blurs and adjusts luminosity) and clear (only over visually rich media; add a 35% dark dimming layer over bright content).
- Use scroll edge effects instead of opaque bar backgrounds. Extend full-screen backgrounds under bars (`backgroundExtensionEffect()`).
- iOS 27 changes: no compatibility opt-out when built with the 27 SDK; Icon Composer 2.0 "sharper rendering mode" for 2027 OS icons; menu bar and context menu item images are reduced by default on iPadOS 27 and macOS 27; bar minimization API renamed. I found no HIG text describing a broader iOS 27 visual redesign beyond these [U].

**Tab bars** [V]:
- For navigation only, never actions. Keep visible across the section. Do not disable or hide tabs. Avoid overflow ("More"). Include labels, single words. Prefer SF Symbols.
- "Avoid applying a similar color to tab labels and content layer backgrounds"; with colorful content, prefer a monochrome bar.
- iPhone: floats at the bottom on Liquid Glass; can minimize on scroll; can host a bottom accessory; "can include a dedicated search tab at the trailing end".
- iPad: at the top, optionally convertible to a sidebar (`sidebarAdaptable`).
- Duo: moves to the side on the outer display.

**Toolbars** [V]:
- Avoid overcrowding; use the system overflow, and a More menu only when needed.
- "Reduce the use of toolbar backgrounds and tinted controls."
- Prefer symbols without borders. One `.prominent` primary action (Done, Submit) on the trailing side.
- Aim for at most three groups; keep text-labeled buttons separate from symbol buttons.
- Titles: concise, under about 15 characters, never the app name. Large titles help orientation on iPhone.
- Use standard Back and Close symbols, not text labels.
- Duo: give each item both a title and a symbol; text-only items do not go into the vertical bar; set `visibilityPriority`.

**Sheets** [V]:
- One sheet at a time. Cancel on the leading edge and Done on the trailing edge for single-view sheets (button placement guidance updated March 24, 2026). Always pair Done with Cancel or Back; never show all three.
- Support swipe to dismiss, with a confirmation if there are unsaved changes.
- iPhone: consider the medium detent and show a grabber for resizable sheets.
- iPad: prefer page or form sheet.
- Use full-screen modal presentation for long multi-step tasks.

**Search placement on iPhone** [V]: three options.
- A search tab in the tab bar (standard tab with a landing page, or button appearance that focuses the field immediately).
- A toolbar: "Place search at the bottom if there's room"; top only when bottom content must stay clear or there is no bottom toolbar.
- Inline with the content it filters, for single-view filtering (a guest list filter fits here).
- iPad: trailing side of the toolbar, or top of the sidebar.

**Layout and adaptivity** [V]:
- "Determine layout based on size classes, not device type or orientation."
- Respect safe areas, margins and layout guides. Avoid fixed widths.
- Support Dynamic Type by restacking horizontally adjacent views and letting rows grow.
- Keep functionality the same across size changes; switch from a tab bar to a sidebar in larger spaces.
- Test in Device Hub, iPad window resizing, iPhone Mirroring, and the Duo simulator.

**Accessibility expectations** [V]:
- Text: "give people the option to enlarge text by at least 200 percent". iOS default 17 pt, minimum 11 pt for custom styles.
- Contrast (WCAG AA values used by Accessibility Inspector): 4.5:1 for text up to 17 pt; 3:1 for text 18 pt and larger; 3:1 for bold text. If not met by default, provide a higher-contrast scheme when Increase Contrast is on. Check light and dark.
- Controls: iOS default 44 x 44 pt, minimum 28 x 28 pt. Buttons page: "a button needs a hit region of at least 44x44 pt". About 12 pt of padding around bezeled elements, 24 pt around non-bezeled.
- Do not convey information by color alone. Label everything for VoiceOver. Offer button alternatives to gestures. Honor Reduce Motion. Avoid timed auto-dismissing UI.

**Accessibility Nutrition Labels** [V]:
- Declared per device type in App Store Connect; shown on product pages on OS 26 and later; searchable.
- Status: "providing these labels will be voluntary to start" but "over time, you'll be required to share accessibility support details to submit new apps and app updates". No mandatory date is published. If you declare nothing, the page shows that support has not been indicated.
- Features: VoiceOver, Voice Control, Larger Text, Dark Interface, Differentiate Without Color Alone, Sufficient Contrast, Reduced Motion, Captions, Audio Descriptions. An optional accessibility URL can be added.
- The bar for any claim: "users must be able to complete all of the common tasks of your app using that feature." Re-evaluate on each update. Misleading claims fall under guideline 2.3.
- Criteria summaries:
  - **VoiceOver**: every common task without sight; concise labels, traits for type and state, logical order, custom actions for drag and drop and gestures, escape for modals, announcements for transient banners. The floor plan canvas (drag, rotate, pinch) needs accessible alternatives before claiming this.
  - **Voice Control**: every tappable element reachable by name or number; voice equivalents for swipes, long presses and drags; visible text matches spoken labels.
  - **Larger Text**: at least 200% or the system maximum (AX3 is over 200%, AX5 over 300% for body); no overlap or severe truncation; Large Content Viewer for bars that cannot grow; system Zoom does not count. **The app's AX1 cap fails this.**
  - **Dark Interface**: dark for all common tasks via Dark Mode or a setting, with sufficient contrast.
  - **Differentiate Without Color Alone**: shapes, icons or text in addition to color (table status, RSVP state, seat assignment state on the floor plan).
  - **Sufficient Contrast**: about 4.5:1 for text and 3:1 for non-text and control states by default or with Increase Contrast, in light and dark, including over translucent backgrounds.
  - **Reduced Motion**: parallax, multi-axis, spinning and auto-advancing motion removed or replaced with fades when the setting is on.
  - **Captions / Audio Descriptions**: only relevant with video or audio content; answer not applicable or unsupported.

---

## 10. Support URL, privacy policy URL, Terms of Use

Sources:
- https://developer.apple.com/help/app-store-connect/reference/platform-version-information/
- https://developer.apple.com/help/app-store-connect/reference/app-information/
- https://developer.apple.com/app-store/review/guidelines/ (1.5, 5.1.1(i), 3.1.2)
- https://developer.apple.com/app-store/subscriptions/
- https://developer.apple.com/app-store/app-privacy-details/

**Support URL** [V]: required. "The URL of the support website you plan to provide for users ... This URL must lead to actual contact information (legal address, email address, telephone number), as may be required by local law, so that users can reach you regarding app issues, general feedback, and feature enhancement requests. Specify the entire URL, including the protocol". Guideline 1.5: "Make sure your app and its Support URL include an easy way to contact you". Marketing URL is optional.

**Privacy Policy URL** [V]: "A URL that links to your company's privacy policy. Required for iOS and macOS apps." Also "Privacy Policy (Required): The URL to your publicly accessible privacy policy." Guideline 5.1.1(i): link in App Store Connect metadata "and within the app in an easily accessible manner".

**HTML or PDF?** [U] None of these pages states a format. Nothing says HTML is required, and nothing says a PDF is acceptable. The wording for the Support URL ("support website", "must lead to actual contact information") points to a web page. Practical view [I]: a PDF privacy policy at a stable public HTTPS URL is not prohibited by any text I found, but it renders poorly in the App Store's in-app browser, cannot be deep-linked by section, and invites reviewer pushback. Use HTML pages for both; keep the PDF as a download. The Support URL should be an HTML page with contact details (`https://aseatawaits.com/help` exists in code and is the right kind of target, provided it shows an email or form and the company's legal contact information).

**Terms of Use (EULA) for auto-renewable subscriptions** [V]:
- Subscriptions page: the sign-up screen must include "Subscription name and duration, and the content or services provided during the subscription period", "Full renewal price, shown clearly and prominently", "A way for current subscribers to sign in or restore purchases", and "your app and App Store metadata must include links to your Terms of Use and Privacy Policy."
- App Information: "Apple provides a standard EULA (End-User License Agreement) that applies in all regions. You may provide a custom license agreement that supersedes the Apple EULA".
- So, in the binary: functional Terms of Use and Privacy Policy links on the paywall (present in `PaywallView.swift` [L]). In metadata: either upload a custom EULA in App Store Connect (App Information > License Agreement) or, if relying on Apple's standard EULA, put a link to it in the App Description. The standard EULA lives at https://www.apple.com/legal/internet-services/itunes/dev/stdeula/ (URL from memory, not fetched today [U]). The description-link convention comes from long-standing App Review 3.1.2 rejection text, not from a page I read today [U].
- Guideline 2.3.2 [V]: description, screenshots and previews must "clearly indicate whether any featured items, levels, subscriptions, etc. require additional purchases". Project memory notes this was an open item from the July 2026 rejection.
- 3.1.2(c) [V]: "Before asking a customer to subscribe, you should clearly describe what the user will get for the price."

---

## Summary of what could not be verified

- Exact day in April 2027 for the SDK and Duo screenshot rules (Apple says only "April 2027").
- "No alpha in the App Store icon" on a live page.
- Any AI chatbot or assistant item in the age rating questionnaire (none exists on the pages or API schema read).
- Whether Apple formally treats the SwiftUI `App` lifecycle as meeting the UIScene requirement (inferred yes; project already generates the scene manifest).
- Safe-area insets and Dynamic Island geometry for all listed devices; iPhone 17 Pro / Pro Max apple.com spec pages.
- Whether the Duo inner display truly renders at 669 x 951 pt and downsamples (inferred from simulator profile versus apple.com panel resolution).
- BIS annual self-classification applicability (eCFR text not reachable).
- Whether a PDF privacy policy or support URL is acceptable (no rule either way).
- The standard EULA URL and the "link it in the description" convention.
- Which label data type Apple expects for other people's contact details entered by the user (no explicit Apple guidance).
- Server-side retention of floor plan images and guest files by the AI gateway and model provider, and whether marketing email is sent (both affect label answers; not inspected).
