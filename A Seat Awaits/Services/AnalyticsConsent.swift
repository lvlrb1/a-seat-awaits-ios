//
//  AnalyticsConsent.swift
//  A Seat Awaits
//
//  The account's product-analytics choice, shared with the website: both
//  platforms read and write `users.analytics_consent` (and the timestamp), so
//  one answer covers both. `nil` means the planner has not been asked yet;
//  until they say yes, analytics stay off.
//
//  The last known answer is cached per account in UserDefaults so a relaunch
//  applies it immediately instead of waiting on the network.
//

import Foundation

nonisolated struct AnalyticsConsentRow: Codable, Sendable, Equatable {
    var analyticsConsent: Bool?

    enum CodingKeys: String, CodingKey {
        case analyticsConsent = "analytics_consent"
    }
}

nonisolated struct AnalyticsConsentUpdate: Encodable, Sendable {
    let analyticsConsent: Bool
    let analyticsConsentAt: String

    enum CodingKeys: String, CodingKey {
        case analyticsConsent = "analytics_consent"
        case analyticsConsentAt = "analytics_consent_at"
    }
}

nonisolated enum AnalyticsConsentCache {
    static func key(userId: String) -> String { "analytics.consent.\(userId)" }

    /// The cached answer for this account: true, false, or nil when never asked.
    static func read(userId: String, defaults: UserDefaults = .standard) -> Bool? {
        defaults.object(forKey: key(userId: userId)) as? Bool
    }

    static func write(_ value: Bool?, userId: String, defaults: UserDefaults = .standard) {
        if let value {
            defaults.set(value, forKey: key(userId: userId))
        } else {
            defaults.removeObject(forKey: key(userId: userId))
        }
    }
}
