//
//  ManageAccountView.swift
//  A Seat Awaits
//
//  The native Manage Account screen. Organizes the account experience into
//  Profile, Plan & Billing, Event Management, Security, Data & Privacy,
//  Support & Legal, Sign Out and a Danger Zone. Reads everything from
//  `AccountStore` and pushes to focused sub-screens; no data or mutation logic
//  lives in this view's body.
//

import SwiftUI

struct ManageAccountView: View {
    let supabase: SupabaseClient

    @State private var store: AccountStore
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @State private var showingSignOutConfirm = false

    init(supabase: SupabaseClient, appState: AppState) {
        self.supabase = supabase
        _store = State(initialValue: AccountStore(supabase: supabase, appState: appState))
    }

    private var snapshot: AccountSnapshot? { store.snapshot }
    private var policy: PlanPolicy { snapshot?.policy ?? .free }

    private var displayName: String {
        snapshot?.fullName ?? appState.currentUser?.displayName ?? "Planner"
    }
    private var email: String? { snapshot?.email ?? appState.currentUser?.email }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    AccountHeroHeader(name: displayName, email: email)
                    VStack(spacing: 16) {
                        if let message = store.loadErrorMessage, snapshot == nil {
                            FeedbackBanner(kind: .error, message: message)
                        }
                        planCard
                        profileSection
                        eventManagementSection
                        securitySection
                        dataPrivacySection
                        supportSection
                        signOutSection
                        dangerZoneSection
                        footer
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 28)
                    .readableWidth(Layout.contentWidth)
                }
            }
            .background(Brand.canvas.ignoresSafeArea())
            .scrollIndicators(.hidden)
            // Lets the hero band draw past the scroll view's side edges.
            .scrollClipDisabled()
            .toolbar(.hidden, for: .navigationBar)
            .ignoresSafeArea(edges: .top)
            .task { if store.snapshot == nil { await store.load() } }
            .refreshable { await store.load() }
            .onChange(of: scenePhase) { _, phase in
                // Refresh billing/profile after a billing action on the web.
                if phase == .active, store.hasLoaded {
                    Task { await store.refreshBillingState() }
                }
            }
            .alert("Sign out?", isPresented: $showingSignOutConfirm) {
                Button("Sign Out", role: .destructive) {
                    Task { await appState.signOut() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You can sign back in anytime.")
            }
        }
    }

    // MARK: - Plan card

    private var planCard: some View {
        NavigationLink {
            SubscriptionSummaryView(store: store)
        } label: {
            HStack(spacing: 13) {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(LinearGradient(colors: [Brand.plum, Brand.purple],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 46, height: 46)
                    .overlay(
                        Image(systemName: "crown.fill")
                            .scaledFont(size: 18, weight: .semibold)
                            .foregroundStyle(.white))

                VStack(alignment: .leading, spacing: 3) {
                    if snapshot == nil && store.isLoading {
                        ProgressView()
                    } else {
                        TitleBadgeRow {
                            Text(planTitle)
                                .scaledFont(size: 16, weight: .bold)
                                .foregroundStyle(Brand.textPrimary)
                        } badge: {
                            if !policy.isFree {
                                StatusBadge(status: policy.status)
                            }
                        }
                        // Wraps rather than truncating: at large text sizes on
                        // a small phone one line cut "25 guests per event" and
                        // the pass count down to an ellipsis.
                        Text(planSubtitle)
                            .scaledFont(size: 13)
                            .foregroundStyle(Brand.textSecondary)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                        if let passLine = passSummaryLine {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Image(systemName: "ticket")
                                    .scaledFont(size: 10, weight: .semibold)
                                Text(passLine)
                                    .scaledFont(size: 12, weight: .semibold)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .foregroundStyle(Brand.accent)
                        }
                    }
                }

                Spacer(minLength: 8)

                Text("Manage")
                    .scaledFont(size: 13, weight: .bold)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(Brand.accent)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .bold)
                    .foregroundStyle(Brand.slate300)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .brandCard(radius: 18)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens Plan & Billing")
        .offset(y: -36)
        .padding(.bottom, -36)
    }

    /// "Pay as you go" for accounts with no plan of their own (not paid, not
    /// grandfathered legacy Free) — those users buy per-event passes instead.
    private var planTitle: String {
        if policy.isFree && snapshot?.isLegacyFree != true {
            return "Pay as you go"
        }
        return "\(policy.planDisplayName) plan"
    }

    private var planSubtitle: String {
        if policy.isPlanEnded {
            return "Plan canceled · free limits apply"
        }
        if policy.isAccessReducedByStatus {
            return "Access limited. Resolve billing to restore your plan"
        }
        if policy.isFree, snapshot?.isLegacyFree != true {
            let ready = snapshot?.unattachedActivePasses.count ?? 0
            switch ready {
            case 0: return "Event Passes & Pro"
            case 1: return "1 Event Pass ready for your next event"
            default: return "\(ready) Event Passes ready to use"
            }
        }
        let limits = policy.limits
        return "\(limits.eventsText) · \(limits.guestsText)"
    }

    // MARK: - Profile

    private var profileSection: some View {
        VStack(spacing: 8) {
            AccountSectionHeader(title: "Profile")
            AccountCardGroup {
                NavigationLink {
                    EditProfileView(store: store)
                } label: {
                    AccountRowLabel(icon: "person.crop.circle",
                                    title: "Edit Profile",
                                    subtitle: displayName)
                }
                .buttonStyle(.plain)

                AccountRowDivider()

                AccountRowLabel(icon: "envelope",
                                title: "Email",
                                value: email,
                                showsChevron: false,
                                badge: emailBadge,
                                badgeTint: emailVerified ? .success : .warning)

                AccountRowDivider()

                AccountRowLabel(icon: "checkmark.shield",
                                title: "Sign-in method",
                                value: snapshot?.authUser.providerLabel ?? "Not set",
                                showsChevron: false)

                if let since = AccountDate.medium(snapshot?.createdDate) {
                    AccountRowDivider()
                    AccountRowLabel(icon: "calendar",
                                    title: "Member since",
                                    value: since,
                                    showsChevron: false)
                }
            }

            if let pending = snapshot?.authUser.pendingEmail {
                FeedbackBanner(kind: .info,
                               message: "Pending email change to \(pending). Check that inbox to confirm it.")
            }
        }
    }

    /// One line surfacing owned Event Passes right on the Account tab, so a
    /// pass holder never has to open Plan & Billing to learn they have one.
    /// Pay-per-event accounts are excluded — their subtitle already counts
    /// passes.
    private var passSummaryLine: String? {
        guard let snap = snapshot else { return nil }
        if policy.isFree && snap.isLegacyFree != true { return nil }
        let active = snap.activePasses
        guard !active.isEmpty else { return nil }
        let ready = snap.unattachedActivePasses.count
        if active.count == 1 {
            return ready == 1 ? "1 Event Pass ready to use" : "1 Event Pass in use"
        }
        if ready == 0 { return "\(active.count) Event Passes in use" }
        return "\(active.count) Event Passes · \(ready) ready to use"
    }

    private var emailVerified: Bool { snapshot?.authUser.isEmailVerified ?? false }
    private var emailBadge: String? {
        guard snapshot != nil else { return nil }
        return emailVerified ? "Verified" : "Unverified"
    }

    // MARK: - Event management

    private var eventManagementSection: some View {
        VStack(spacing: 8) {
            AccountSectionHeader(title: "Event Management")
            AccountCardGroup {
                NavigationLink {
                    CollaboratorsView(supabase: supabase)
                } label: {
                    AccountRowLabel(icon: "person.2",
                                    title: "Collaborators",
                                    subtitle: "Manage who has access to your events.")
                }
                .buttonStyle(.plain)

                AccountRowDivider()

                NavigationLink {
                    GuestListExportView(store: store, policy: policy)
                } label: {
                    AccountRowLabel(icon: "square.and.arrow.up",
                                    title: "Export guest lists",
                                    subtitle: "Download an event's guest list as a spreadsheet.")
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Security

    private var securitySection: some View {
        VStack(spacing: 8) {
            AccountSectionHeader(title: "Security")
            AccountCardGroup {
                NavigationLink {
                    AccountSecurityView(store: store)
                } label: {
                    AccountRowLabel(icon: "lock.shield",
                                    title: "Security",
                                    subtitle: securitySubtitle)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var securitySubtitle: String {
        guard let user = snapshot?.authUser else { return "Password and sessions" }
        return user.isPasswordAccount ? "Change password, sign out everywhere" : "Signed in with \(user.providerLabel)"
    }

    // MARK: - Data & privacy

    private var dataPrivacySection: some View {
        VStack(spacing: 8) {
            AccountSectionHeader(title: "Data & Privacy")
            AccountCardGroup {
                NavigationLink {
                    AccountDataPrivacyView(store: store)
                } label: {
                    AccountRowLabel(icon: "hand.raised",
                                    title: "Data & Privacy",
                                    subtitle: "Export your data, privacy & terms.")
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Support & legal

    private var supportSection: some View {
        VStack(spacing: 8) {
            AccountSectionHeader(title: "Support & Legal")
            AccountCardGroup {
                AccountButtonRow(icon: "questionmark.circle", title: "Help & Support") {
                    openURL(AccountLinks.helpCenter)
                }
                AccountRowDivider()
                AccountButtonRow(icon: "envelope.open", title: "Contact Support") {
                    openURL(AccountLinks.supportEmail)
                }
                AccountRowDivider()
                AccountButtonRow(icon: "hand.raised.circle", title: "Privacy Policy") {
                    openURL(AccountLinks.privacyPolicy)
                }
                AccountRowDivider()
                AccountButtonRow(icon: "doc.text", title: "Terms of Service") {
                    openURL(AccountLinks.termsOfService)
                }
                // Passive rating entry point (never a prompt). Hidden until the
                // App Store ID is filled in from App Store Connect.
                if let reviewURL = AppStoreIDs.writeReviewURL {
                    AccountRowDivider()
                    AccountButtonRow(icon: "star", title: "Rate A Seat Awaits") {
                        openURL(reviewURL)
                    }
                }
            }
        }
    }

    // MARK: - Sign out

    private var signOutSection: some View {
        AccountCardGroup {
            AccountButtonRow(icon: "rectangle.portrait.and.arrow.right",
                             title: "Sign Out",
                             tint: Brand.danger,
                             showsChevron: false) {
                showingSignOutConfirm = true
            }
        }
    }

    // MARK: - Danger zone

    private var dangerZoneSection: some View {
        VStack(spacing: 8) {
            AccountSectionHeader(title: "Danger Zone")
            AccountCardGroup {
                NavigationLink {
                    DeleteAccountView(store: store)
                } label: {
                    AccountRowLabel(icon: "trash",
                                    title: "Delete Account",
                                    subtitle: "Permanently delete your account and data.",
                                    tint: Brand.danger)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Text("A Seat Awaits")
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Brand.textSecondary)
            Text(Self.versionString)
                .scaledFont(size: 12)
                .foregroundStyle(Brand.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private static var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(version) (\(build))"
    }
}
