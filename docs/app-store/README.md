# A Seat Awaits iOS: App Store modernization, November 2026

Everything from the modernization pass on branch `claude/ios-app-modernization-a9a38f`. Nothing here has been submitted, released, pushed or merged.

**Do not push this branch until the billing-column guard is on production.** The repository is public on GitHub, and these documents and the migration describe a hole that is still open there.

| Document | What it is |
|---|---|
| [01-gap-analysis.md](01-gap-analysis.md) | Website vs. iOS, what was broken, what is still missing |
| [02-platform-research.md](02-platform-research.md) | Review guidelines, submission rules, iPhone Duo, iOS 27, with sources |
| [03-work-list-and-plan.md](03-work-list-and-plan.md) | The scored list, what was chosen and why, the plan |
| [04-review-audit.md](04-review-audit.md) | Guideline-by-guideline audit and remaining risks |
| [05-app-store-listing.md](05-app-store-listing.md) | Name, subtitle, keywords, description, screenshots |
| [06-app-review-notes.md](06-app-review-notes.md) | Demo account and the notes for App Review |
| [07-privacy-and-compliance.md](07-privacy-and-compliance.md) | Privacy label, age rating, export compliance, URLs |
| [08-testing.md](08-testing.md) | What was tested, how, and what was not |
| [09-submission-checklist.md](09-submission-checklist.md) | The steps only you can do |
| [demo-account/](demo-account/) | Seed script for the reviewer's demo wedding |
| [screenshots/](screenshots/) | App Store screenshots at the accepted sizes |
| [research/](research/) | The full research notes behind the summaries |

## Start here

Three things need you before this can be submitted:

1. **Sign in as the reviewer's demo account once.** It was seeded on production on 2026-11-27 and the data verified; the sign-in was not re-tested.
2. **A signed-in user can edit their own billing flags** through the public API. The fix is a migration that is on staging only.
3. **Sandbox purchases were not re-tested.** Buy each product once on TestFlight.
