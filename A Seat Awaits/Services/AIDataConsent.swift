//
//  AIDataConsent.swift
//  A Seat Awaits
//
//  Explicit permission for sending a planner's guest list or floor plan to the
//  third-party AI services that power AI import (App Store Review Guideline
//  5.1.2(i): disclose where personal data is shared with third-party AI and
//  get explicit permission first).
//
//  The choice is stored per account in UserDefaults, so signing in as someone
//  else on the same phone asks again. It is versioned: if the providers or the
//  data sent ever change, bump `version` and everyone is asked again. The
//  permission can be withdrawn at any time from Account, Data & Privacy.
//

import Foundation

nonisolated enum AIDataConsent {

    /// Bump when the disclosure changes materially (a new provider, new data).
    static let version = 1

    /// The services the import functions call. Shown verbatim in the consent
    /// sheet and in Data & Privacy, so keep it in step with the edge functions
    /// (`ai-import-guests`, `ai-import-floorplan`).
    static let providers = "OpenAI and Anthropic, through Vercel AI Gateway"

    static func key(userId: String) -> String {
        "ai.consent.v\(version).\(userId)"
    }

    /// True only when this account has explicitly allowed the current version.
    /// No account (nil id) never counts as consent.
    static func isGranted(userId: String?, defaults: UserDefaults = .standard) -> Bool {
        guard let userId, !userId.isEmpty else { return false }
        return defaults.bool(forKey: key(userId: userId))
    }

    static func set(_ granted: Bool, userId: String?, defaults: UserDefaults = .standard) {
        guard let userId, !userId.isEmpty else { return }
        if granted {
            defaults.set(true, forKey: key(userId: userId))
        } else {
            defaults.removeObject(forKey: key(userId: userId))
        }
    }
}

/// What is about to be sent, which decides the wording of the disclosure.
nonisolated enum AIDataKind: Equatable, Sendable {
    case guestList
    case floorPlan

    var title: String {
        switch self {
        case .guestList: return "Use AI to read your guest list?"
        case .floorPlan: return "Use AI to read your floor plan?"
        }
    }

    /// One sentence on what leaves the device.
    var whatIsSent: String {
        switch self {
        case .guestList:
            return "The list or spreadsheet you provide, including any guest names, email addresses, phone numbers and notes in it."
        case .floorPlan:
            return "The floor plan image or PDF you choose, including any names or notes written on it."
        }
    }

    var purpose: String {
        switch self {
        case .guestList:
            return "To turn it into a clean guest list with households, partners and dietary notes. We don't use it for anything else."
        case .floorPlan:
            return "To find the room, tables, seats and fixtures so we can rebuild the layout. We don't use it for anything else."
        }
    }
}
