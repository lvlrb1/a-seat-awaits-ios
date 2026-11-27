# Privacy label, age rating and compliance answers

These are the answers to give in App Store Connect. They are based on what the app and its one SDK (PostHog 3.98.2) send, read from the source, not on defaults.

## App Privacy ("nutrition label")

**Do you or your third-party partners collect data from this app?** Yes.

**Is any data used to track the user?** No. There is no advertising SDK, no IDFA, and data is not linked with third-party data for advertising or shared with data brokers. No App Tracking Transparency prompt is needed.

| Data type | Collected | Linked to the user | Purposes | Where it comes from |
|---|---|---|---|---|
| Contact Info: Email Address | Yes | Yes | App Functionality; Analytics | Account sign-up. Sent to PostHog as a person property only after the user opts in to analytics |
| Contact Info: Name | Yes | Yes | App Functionality; Analytics | Account profile. Same PostHog note |
| Contacts | Yes | Yes | App Functionality | Guest names, and any guest emails or notes the host types or imports. See the note below |
| User Content: Photos or Videos | Yes | Yes | App Functionality | A floor plan photo or scan the user chooses for AI import |
| User Content: Other User Content | Yes | Yes | App Functionality | Events, tables, floor plans, guest list files |
| Identifiers: User ID | Yes | Yes | App Functionality; Analytics | The account id; PostHog's distinct id after opt-in |
| Purchases: Purchase History | Yes | Yes | App Functionality | App Store transactions are sent to our server to grant the pass or plan |
| Usage Data: Product Interaction | Yes | Yes | Analytics | PostHog events (for example "event created"), only after opt-in |

Not collected: Location (PostHog's IP-based location is switched off), Device ID, Advertising Data, Browsing or Search History, Health, Financial Info, Sensitive Info, Diagnostics (PostHog's crash capture is off), Customer Support data (support is by email outside the app).

**Two judgment calls:**
1. **Contacts.** Apple defines it as "a list of contacts in the user's phone, address book, or social graph". The app never reads the address book. But a guest list is a list of other people's names and sometimes emails, so I declared it. Over-declaring costs nothing; under-declaring is a rejection reason. If you would rather follow the narrow definition, drop Contacts and keep Other User Content.
2. **Optional collection still has to be declared.** Analytics are opt-in, but Apple's exemption for optional data only covers data the user submits themselves in a clearly optional form, which this is not.

These answers match `PrivacyInfo.xcprivacy` in the app.

## Third-party AI (guideline 5.1.2(i))

| Question | Answer |
|---|---|
| Is personal data shared with third-party AI? | Yes, only when the user runs AI import |
| What | The pasted or uploaded guest list, or the chosen floor plan image or PDF |
| Who | OpenAI and Anthropic, through Vercel AI Gateway |
| Permission | Asked before first use, per account, revocable in Account, Data & Privacy |
| Does the privacy policy cover it? | The policy (dated 2026-11-23) covers the iOS app and App Store billing. **Confirm it names the AI providers**; I did not read the PDF's full text myself |

## Age rating

Every answer is None or No, which gives **4+**.

| Question | Answer |
|---|---|
| Violence (cartoon, realistic, prolonged graphic) | None |
| Sexual content or nudity | None |
| Profanity or crude humor | None |
| Alcohol, tobacco or drug use or references | None |
| Mature or suggestive themes | None |
| Horror or fear themes | None |
| Medical or treatment information | None |
| Gambling, simulated gambling, contests | None |
| Unrestricted web access | No |
| User-generated content | No. Shared events are visible only to invited collaborators |
| Messaging or chat | No |
| Advertising | No |
| Social media features | No |
| Shared location | No |
| Dating and relationships | No |
| In-app controls (parental controls, age assurance) | No |

Check the terms of service for a minimum age. If they set one above 4, raise the rating to match.

## Export compliance

**Does your app use encryption?** Only HTTPS through the operating system, which is exempt. `ITSAppUsesNonExemptEncryption` is already `NO` in the app, so App Store Connect will not ask on each upload. No documentation is needed.

## Content rights

The app contains no third-party content.

## URLs

| Field | URL | Status |
|---|---|---|
| Privacy Policy | https://aseatawaits.com/privacy.pdf | Live (200, PDF) |
| Terms of Use | https://aseatawaits.com/terms.pdf in the app; Apple's standard EULA in the description | Live (200, PDF) |
| Support | https://aseatawaits.com/help | Live (200) |
| Universal links | https://aseatawaits.com/.well-known/apple-app-site-association | Live (200) |

Apple does not say the policy must be HTML, but a web page is the safer form and reads better on a phone. Publishing `/privacy` and `/terms` as pages would remove the question.

## Not a review item, but yours to decide

**Texas SB 2420** (in effect since June 4, 2026, with similar laws in Utah and Louisiana). Apple's guidance says developers must check a user's age range through the Declared Age Range API in those states and handle parental consent changes. The app does not. Apple does not enforce this in review. Whether it applies to a planning tool for adults is a question for counsel.

## Accessibility labels on the product page

These are optional. Based on what was tested:

| Label | Declare? |
|---|---|
| VoiceOver | Yes, if you confirm the main flows by ear on a device. Labels, hints and non-swipe alternatives are in the code, but I did not run VoiceOver |
| Dark Interface | Yes |
| Sufficient Contrast | Likely. The theme has contrast unit tests |
| Larger Text | **No.** Text is capped at the first accessibility size (about 165%); the label needs 200% |
| Differentiate Without Color Alone | Likely. Seat status uses text pills as well as color |
| Reduced Motion | Partly. The floor plan honors it; not audited everywhere |
