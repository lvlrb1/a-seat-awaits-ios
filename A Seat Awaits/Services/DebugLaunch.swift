//
//  DebugLaunch.swift
//  A Seat Awaits
//
//  DEBUG BUILDS ONLY. Everything in this file is compiled out of Release, so
//  none of it ships to the App Store.
//
//  Lets a development build be started straight into a signed-in screen from
//  the command line, for layout checks and App Store screenshots on simulators
//  that nobody is tapping on:
//
//    SIMCTL_CHILD_ASA_UITEST_EMAIL=…  SIMCTL_CHILD_ASA_UITEST_PASSWORD=… \
//    SIMCTL_CHILD_ASA_UITEST_ROUTE="event:Emma & James's Wedding:tables" \
//    xcrun simctl launch <udid> heartlineeventsolutionsllc.A-Seat-Awaits.dev
//
//  Routes: `events` (default), `find`, `account`, `event:<name>` and
//  `event:<name>:guests|tables|more`. Credentials are read from the process
//  environment only and are never stored.
//

#if DEBUG
import Foundation

enum DebugLaunch {

    enum Tab: String { case events, find, account }

    struct Route: Equatable {
        var tab: Tab = .events
        var eventName: String?
        /// 0 Guests, 1 Tables, 2 More.
        var workspaceTab: Int?
    }

    private static let environment = ProcessInfo.processInfo.environment

    static var credentials: (email: String, password: String)? {
        guard let email = environment["ASA_UITEST_EMAIL"], !email.isEmpty,
              let password = environment["ASA_UITEST_PASSWORD"], !password.isEmpty else { return nil }
        return (email, password)
    }

    static let route: Route = parse(environment["ASA_UITEST_ROUTE"])

    static func parse(_ raw: String?) -> Route {
        guard let raw, !raw.isEmpty else { return Route() }
        let parts = raw.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        switch parts.first {
        case "find": return Route(tab: .find)
        case "account": return Route(tab: .account)
        case "event" where parts.count >= 2:
            let tabs = ["guests": 0, "tables": 1, "more": 2]
            // The name may itself contain colons; the last part is a tab only
            // when it names one.
            if parts.count >= 3, let tab = tabs[parts[parts.count - 1]] {
                return Route(tab: .events,
                             eventName: parts[1..<(parts.count - 1)].joined(separator: ":"),
                             workspaceTab: tab)
            }
            return Route(tab: .events, eventName: parts.dropFirst().joined(separator: ":"))
        default:
            return Route()
        }
    }
}
#endif
