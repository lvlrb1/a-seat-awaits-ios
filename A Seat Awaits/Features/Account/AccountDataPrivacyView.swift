//
//  AccountDataPrivacyView.swift
//  A Seat Awaits
//
//  Data & Privacy: download a local, RLS-scoped export of your data, read the
//  legal documents, and reach account deletion. The export is assembled by
//  `AccountStore` from authenticated Supabase queries and shared via the system
//  share sheet — it never includes tokens, credentials or Stripe secrets.
//
//  Two sharing choices live here and can be changed at any time: product
//  analytics (off until allowed; the same account-level choice the website's
//  consent banner records) and AI import (permission to send a guest list or
//  floor plan to the third-party AI services that read it).
//

import SwiftUI

struct AccountDataPrivacyView: View {
    @Bindable var store: AccountStore
    @Environment(\.openURL) private var openURL
    @Environment(AppState.self) private var appState

    /// Mirrors `AIDataConsent` (UserDefaults) so the toggle redraws on change.
    @State private var aiAllowed = false
    @State private var consentError: String?

    @State private var exportError: String?
    @State private var partialNotice: String?
    @State private var exported: ExportedDocument?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                exportCard
                sharingCard
                legalCard
                deleteCard
            }
            .padding(18)
            .readableWidth(Layout.contentWidth)
        }
        .background(Brand.canvas.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .navigationTitle("Data & Privacy")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { aiAllowed = AIDataConsent.isGranted(userId: appState.currentUserId) }
        .task { await appState.loadAnalyticsConsent() }
        #if canImport(UIKit)
        .sheet(item: $exported) { doc in
            ShareSheet(items: [doc.url])
        }
        #endif
    }

    // MARK: - Export

    private var exportCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Brand.accent.opacity(0.12))
                    Image(systemName: "square.and.arrow.down")
                        .scaledFont(size: 20, weight: .semibold)
                        .foregroundStyle(Brand.accent)
                }
                .frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Download My Data")
                        .scaledFont(size: 16, weight: .bold)
                        .foregroundStyle(Brand.textPrimary)
                    Text("A JSON file with your profile, subscription, events, guests, floor plans and preferences.")
                        .scaledFont(size: 13)
                        .foregroundStyle(Brand.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let partialNotice {
                FeedbackBanner(kind: .info, message: partialNotice)
            }
            if let exportError {
                FeedbackBanner(kind: .error, message: exportError)
            }

            Button {
                Task { await exportData() }
            } label: {
                if store.isExporting {
                    HStack(spacing: 8) { ProgressView().tint(.white); Text("Preparing…") }
                } else {
                    Text("Export My Data")
                }
            }
            .buttonStyle(.primaryBrand)
            .disabled(store.isExporting)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private func exportData() async {
        exportError = nil
        partialNotice = nil
        switch await store.exportPersonalData() {
        case .success(let result):
            if result.isPartial {
                partialNotice = "Some sections couldn't be included (\(result.partialFailures.joined(separator: ", "))). The export is partial."
            }
            exported = ExportedDocument(url: result.url)
        case .failure(let error):
            exportError = AccountStore.message(for: error)
        }
    }

    // MARK: - Sharing choices

    private var sharingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: Binding(
                get: { appState.analyticsConsent == true },
                set: { granted in
                    Task {
                        consentError = nil
                        if await appState.setAnalyticsConsent(granted) == false {
                            consentError = "Saved on this device. We couldn't update your account, so the website may still show your old choice."
                        }
                    }
                })) {
                sharingLabel(title: "Share usage analytics",
                             text: "Helps us see which features are used and where the app gets in your way. Never your guests' names or details, and never used for ads.")
            }
            .tint(Brand.primaryFill)

            Brand.hairline.frame(height: 1)

            Toggle(isOn: Binding(
                get: { aiAllowed },
                set: { granted in
                    aiAllowed = granted
                    AIDataConsent.set(granted, userId: appState.currentUserId)
                    Analytics.capture(.aiConsentAnswered, ["kind": "settings", "granted": granted])
                })) {
                sharingLabel(title: "Allow AI import",
                             text: "Lets AI import send the guest list or floor plan you choose to third-party AI services (\(AIDataConsent.providers)) to read it. Off means we ask before each first use.")
            }
            .tint(Brand.primaryFill)

            if let consentError {
                FeedbackBanner(kind: .info, message: consentError)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private func sharingLabel(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .scaledFont(size: 16, weight: .bold)
                .foregroundStyle(Brand.textPrimary)
            Text(text)
                .scaledFont(size: 13)
                .foregroundStyle(Brand.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.trailing, 8)
    }

    // MARK: - Legal

    private var legalCard: some View {
        AccountCardGroup {
            AccountButtonRow(icon: "hand.raised.circle", title: "Privacy Policy") {
                openURL(AccountLinks.privacyPolicy)
            }
            AccountRowDivider()
            AccountButtonRow(icon: "doc.text", title: "Terms of Service") {
                openURL(AccountLinks.termsOfService)
            }
        }
    }

    // MARK: - Delete

    private var deleteCard: some View {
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
