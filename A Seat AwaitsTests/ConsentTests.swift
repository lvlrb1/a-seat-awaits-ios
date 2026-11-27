//
//  ConsentTests.swift
//  A Seat AwaitsTests
//
//  The two sharing choices: AI import (guideline 5.1.2(i)) and product
//  analytics (shared with the website's consent banner).
//

import Foundation
import Testing
@testable import A_Seat_Awaits

@Suite("AI data consent")
struct AIDataConsentTests {

    private func freshDefaults() -> UserDefaults {
        let name = "consent-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("Nothing is granted until the planner says yes")
    func defaultsToNotGranted() {
        let defaults = freshDefaults()
        #expect(AIDataConsent.isGranted(userId: "user-1", defaults: defaults) == false)
    }

    @Test("A signed-out or empty account can never hold consent")
    func noAccountNoConsent() {
        let defaults = freshDefaults()
        AIDataConsent.set(true, userId: nil, defaults: defaults)
        AIDataConsent.set(true, userId: "", defaults: defaults)
        #expect(AIDataConsent.isGranted(userId: nil, defaults: defaults) == false)
        #expect(AIDataConsent.isGranted(userId: "", defaults: defaults) == false)
    }

    @Test("Consent is per account, so a second planner on the same phone is asked again")
    func perAccount() {
        let defaults = freshDefaults()
        AIDataConsent.set(true, userId: "user-1", defaults: defaults)
        #expect(AIDataConsent.isGranted(userId: "user-1", defaults: defaults))
        #expect(AIDataConsent.isGranted(userId: "user-2", defaults: defaults) == false)
    }

    @Test("Consent can be withdrawn")
    func withdraw() {
        let defaults = freshDefaults()
        AIDataConsent.set(true, userId: "user-1", defaults: defaults)
        AIDataConsent.set(false, userId: "user-1", defaults: defaults)
        #expect(AIDataConsent.isGranted(userId: "user-1", defaults: defaults) == false)
    }

    @Test("The storage key carries the disclosure version, so a changed disclosure asks again")
    func versionedKey() {
        #expect(AIDataConsent.key(userId: "abc") == "ai.consent.v\(AIDataConsent.version).abc")
    }

    @Test("Each disclosure names what is sent and why, and the providers are named")
    func disclosureCopy() {
        for kind in [AIDataKind.guestList, .floorPlan] {
            #expect(!kind.title.isEmpty)
            #expect(!kind.whatIsSent.isEmpty)
            #expect(!kind.purpose.isEmpty)
        }
        #expect(AIDataConsent.providers.contains("OpenAI"))
        #expect(AIDataConsent.providers.contains("Anthropic"))
    }
}

@Suite("Analytics consent")
struct AnalyticsConsentTests {

    private func freshDefaults() -> UserDefaults {
        let name = "analytics-consent-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("The cache distinguishes never asked from declined")
    func triState() {
        let defaults = freshDefaults()
        #expect(AnalyticsConsentCache.read(userId: "u", defaults: defaults) == nil)
        AnalyticsConsentCache.write(false, userId: "u", defaults: defaults)
        #expect(AnalyticsConsentCache.read(userId: "u", defaults: defaults) == false)
        AnalyticsConsentCache.write(true, userId: "u", defaults: defaults)
        #expect(AnalyticsConsentCache.read(userId: "u", defaults: defaults) == true)
        AnalyticsConsentCache.write(nil, userId: "u", defaults: defaults)
        #expect(AnalyticsConsentCache.read(userId: "u", defaults: defaults) == nil)
    }

    @Test("The server row decodes a null choice as not asked")
    func decodesNull() throws {
        let rows = try JSONDecoder().decode([AnalyticsConsentRow].self,
                                            from: Data(#"[{"analytics_consent":null}]"#.utf8))
        #expect(rows.first?.analyticsConsent == nil)
        let granted = try JSONDecoder().decode([AnalyticsConsentRow].self,
                                               from: Data(#"[{"analytics_consent":true}]"#.utf8))
        #expect(granted.first?.analyticsConsent == true)
    }

    @Test("The update writes the same columns the website's banner writes")
    func encodesWebColumns() throws {
        let data = try JSONEncoder().encode(
            AnalyticsConsentUpdate(analyticsConsent: true, analyticsConsentAt: "2026-11-27T00:00:00Z"))
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["analytics_consent"] as? Bool == true)
        #expect(object["analytics_consent_at"] as? String == "2026-11-27T00:00:00Z")
    }

    @Test("Shared events use the website's exact event names")
    func eventNamesMatchWeb() {
        #expect(AnalyticsEvent.eventCreated.rawValue == "event_created")
        #expect(AnalyticsEvent.guestImportCompleted.rawValue == "guest_import_completed")
        #expect(AnalyticsEvent.seatingCompleted.rawValue == "seating_completed")
        #expect(AnalyticsEvent.qrCodePublished.rawValue == "qr_code_published")
        #expect(AnalyticsEvent.passCheckoutStarted.rawValue == "pass_checkout_started")
        #expect(AnalyticsEvent.passPurchaseCompleted.rawValue == "pass_purchase_completed")
        #expect(AnalyticsEvent.autoSeatApplied.rawValue == "auto_seat_applied")
        #expect(AnalyticsEvent.guestLookupSubmitted.rawValue == "guest_lookup_submitted")
        // Names are unique and snake_case.
        let names = AnalyticsEvent.allCases.map(\.rawValue)
        #expect(Set(names).count == names.count)
        #expect(names.allSatisfy { $0.range(of: "^[a-z][a-z0-9_]*$", options: .regularExpression) != nil })
    }
}
