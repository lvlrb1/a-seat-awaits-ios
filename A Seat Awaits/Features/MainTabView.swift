//
//  MainTabView.swift
//  A Seat Awaits
//
//  The signed-in shell: Events, the guest-facing Find Your Table lookup, and
//  Account — a native iOS tab bar per the design.
//

import SwiftUI

struct MainTabView: View {
    let supabase: SupabaseClient

    private enum Section: Hashable { case events, find, account }

    @State private var selection: Section = {
        #if DEBUG
        switch DebugLaunch.route.tab {
        case .events: return .events
        case .find: return .find
        case .account: return .account
        }
        #else
        return .events
        #endif
    }()

    var body: some View {
        TabView(selection: $selection) {
            Tab("Events", systemImage: "calendar", value: Section.events) {
                EventListView(supabase: supabase)
                    .tint(Brand.accent)
            }
            Tab("Find Table", systemImage: "magnifyingglass", value: Section.find) {
                FindYourTableView(supabase: supabase)
                    .tint(Brand.accent)
            }
            Tab("Account", systemImage: "person.crop.circle", value: Section.account) {
                AccountView()
                    .tint(Brand.accent)
            }
        }
        // Tab-bar tint. The floating glass bar renders the selected label in
        // this exact color on every screen — it does not adapt it to the
        // backdrop — so it must survive both the plum hero (dark glass, where
        // vibrancy washes out dark colors: plum turned invisible) and light
        // screens (light pill, where lilac turned invisible). Saturated violet
        // is the one brand color that reads on both. Content inside each tab
        // keeps the usual plum/lilac accent via the inner .tint above.
        .tint(Brand.purple)
    }
}
