//
//  Analytics.swift
//  A Seat Awaits
//
//  Thin wrapper around the PostHog SDK so call sites never touch PostHogSDK
//  directly. The API key is PostHog's *public* project key (safe to ship in the
//  binary: it can only ingest events, never read them), so it lives here
//  rather than in the Secrets plists.
//
//  Consent: analytics are OFF until the signed-in account has opted in. The
//  choice is the same one the website's consent banner records
//  (`users.analytics_consent`), so a planner who declined on the web is not
//  tracked on iOS, and one choice covers both. `AppState` loads it after
//  sign-in and calls `setConsent`. While opted out the SDK captures, stores
//  and sends nothing, so nothing is collected before sign-in either.
//
//  Event names and properties mirror the website's `useAnalytics().qualify`
//  events (`app/composables/useAnalytics.ts`) so the two platforms can be
//  compared in one PostHog insight; every event carries `platform: ios`.
//  Properties are ids, counts and enums only. Never guest names, emails or
//  free text. The website's sign-up events have no iOS twin: nothing is
//  captured before sign-in, because the account's choice isn't known yet.
//

import Foundation
import PostHog

/// The events the app captures. Raw values are the PostHog event names; the
/// ones shared with the website use the website's exact names.
nonisolated enum AnalyticsEvent: String, CaseIterable, Sendable {
    // Shared with the website.
    case sampleEventViewed = "sample_event_viewed"
    case eventCreated = "event_created"
    case guestImportCompleted = "guest_import_completed"
    case guestImportFailed = "guest_import_failed"
    case seatingCompleted = "seating_completed"
    case autoSeatApplied = "auto_seat_applied"
    case autoSeatUndone = "auto_seat_undone"
    case qrTablematesToggled = "qr_tablemates_toggled"
    case shareLinkGenerated = "share_link_generated"
    case qrCodePublished = "qr_code_published"
    case guestLookupSubmitted = "guest_lookup_submitted"
    case viewPricing = "view_pricing"
    case passCheckoutStarted = "pass_checkout_started"
    case passPurchaseCompleted = "pass_purchase_completed"
    case floorplanAiAnalyzed = "floorplan_ai_analyzed"
    case floorplanAiApplied = "floorplan_ai_applied"

    // iOS only.
    case aiConsentAnswered = "ai_consent_answered"
    case analyticsConsentAnswered = "analytics_consent_answered"
    case subscriptionCheckoutStarted = "subscription_checkout_started"
    case subscriptionPurchaseCompleted = "subscription_purchase_completed"
    case purchasesRestored = "purchases_restored"
    case floorPlanExported = "floor_plan_exported"
    case guestListExported = "guest_list_exported"
    case guestSeatedByDrag = "guest_seated_by_drag"
    case workspaceLayoutChanged = "workspace_layout_changed"
}

enum Analytics {

    private static let apiKey = "phc_usrCXybjuGFzXpTP32xTMSoroAFv5ehxNmrt5m5UobjA"
    /// PostHog US Cloud ingestion host. Change to https://eu.i.posthog.com if
    /// the PostHog project ever moves to the EU region.
    private static let host = "https://us.i.posthog.com"

    #if DEBUG
    private static let environment = "development"
    #else
    private static let environment = "production"
    #endif

    /// False under XCTest (the test target launches the real app as its host).
    private static var isConfigured = false

    /// Sets up the SDK, opted out. Call once, before any capture/identify.
    static func configure() {
        // Don't send analytics from test runs. Without setup, later calls are
        // no-ops.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        let config = PostHogConfig(projectToken: apiKey, host: host)
        // Nothing is captured until the account opts in (see `setConsent`).
        config.optOut = true
        // "Application Opened" / "Application Backgrounded" for session counts.
        config.captureApplicationLifecycleEvents = true
        // UIKit screen-name swizzling reports SwiftUI hosting controllers, not
        // real screens; the named events below are the signal.
        config.captureScreenViews = false
        // No session replay and no autocapture of taps: the app shows other
        // people's names (guest lists), which must never be recorded.
        config.sessionReplay = false
        config.captureElementInteractions = false
        // Feature flags aren't used; skip the extra request on launch.
        config.preloadFeatureFlags = false
        config.sendFeatureFlagEvent = false
        PostHogSDK.shared.setup(config)
        isConfigured = true
    }

    /// Applies the account's analytics choice. `false` (or unknown) stops all
    /// capture and drops the identified user.
    static func setConsent(_ granted: Bool) {
        guard isConfigured else { return }
        if granted {
            guard PostHogSDK.shared.isOptOut() else { return }
            PostHogSDK.shared.optIn()
            // Stamped on every event so iOS and dev builds are filterable.
            // `$geoip_disable` stops PostHog deriving a location from the IP
            // address: the app has no use for where a planner is.
            PostHogSDK.shared.register(["environment": environment,
                                        "platform": "ios",
                                        "$geoip_disable": true])
        } else {
            guard !PostHogSDK.shared.isOptOut() else { return }
            PostHogSDK.shared.reset()
            PostHogSDK.shared.optOut()
        }
    }

    /// Ties events to the signed-in account. Safe to call repeatedly with the
    /// same user. Ignored while opted out.
    static func identify(_ user: AuthUser) {
        guard isConfigured, !PostHogSDK.shared.isOptOut() else { return }
        var properties: [String: Any] = [:]
        if let email = user.email { properties["email"] = email }
        if let name = user.userMetadata?.fullName { properties["name"] = name }
        PostHogSDK.shared.identify(user.id, userProperties: properties)
    }

    /// Clears the identified user on sign-out and stops capture until the next
    /// account's choice is known.
    static func reset() {
        guard isConfigured else { return }
        PostHogSDK.shared.reset()
        PostHogSDK.shared.optOut()
    }

    /// Captures an event. A no-op while opted out.
    static func capture(_ event: AnalyticsEvent, _ properties: [String: Any] = [:]) {
        guard isConfigured else { return }
        PostHogSDK.shared.capture(event.rawValue, properties: properties.isEmpty ? nil : properties)
    }
}
