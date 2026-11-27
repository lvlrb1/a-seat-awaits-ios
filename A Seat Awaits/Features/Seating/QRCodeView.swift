//
//  QRCodeView.swift
//  A Seat Awaits
//
//  The "Share Event" screen: a scannable guest QR code with the public link,
//  share / copy / open actions, and a privacy note. The QR image is generated
//  locally (Core Image) and shared as a clean PNG — never a screenshot of the
//  screen. Presentation here; all logic lives in `QRCodeStore`.
//

import SwiftUI

struct QRCodeView: View {
    @State private var store: QRCodeStore
    @Environment(\.dismiss) private var dismiss

    init(event: Event, supabase: SupabaseClient, currentUserID: String?, baseURL: URL) {
        _store = State(initialValue: QRCodeStore(event: event,
                                                 supabase: supabase,
                                                 currentUserID: currentUserID,
                                                 baseURL: baseURL))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    header
                    qrSection
                    if let url = store.shareURL { linkLabel(url) }
                    actions
                    tablematesToggle
                    privacyNote
                }
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .background(Brand.canvas)
            .navigationTitle("Share Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
            }
        }
        // On iPad, present as a form sheet — the QR card is a fixed 288pt
        // square and looks lost in a near-fullscreen page sheet.
        .presentationSizing(.form)
        .task { await store.prepare() }
        #if canImport(UIKit)
        .sheet(item: $store.shareItem) { payload in
            ShareSheet(items: [
                QRCodeShareItem(fileURL: payload.fileURL,
                                title: "Find Your Table at \(payload.eventName)"),
                payload.link
            ])
        }
        #endif
    }

    // MARK: - Sections

    private var header: some View {
        VStack(spacing: 6) {
            Text("Scan to find your seat")
                .scaledFont(size: 15)
                .foregroundStyle(Brand.textSecondary)
            Text(store.eventName)
                .scaledFont(size: 22, weight: .bold)
                .tracking(-0.2)
                .multilineTextAlignment(.center)
                .foregroundStyle(Brand.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    @ViewBuilder private var qrSection: some View {
        switch store.phase {
        case .loading, .ready:
            whiteQRCard
        case .missingTokenOwnerOnly:
            notice(icon: "qrcode",
                   title: "No guest link yet",
                   message: "This event does not have a guest lookup link yet. Only the event owner can create one.")
        case .disabled:
            notice(icon: "lock.fill",
                   title: "Guest lookup is off",
                   message: "Previously shared codes and links no longer work for this event.")
        case .failed(let message):
            VStack(spacing: 14) {
                notice(icon: "exclamationmark.triangle.fill",
                       title: "Couldn't create the QR code",
                       message: message)
                Button("Retry") { Task { await store.retry() } }
                    .buttonStyle(.secondaryOutline)
            }
        }
    }

    /// Always-white card so the exported-style code reads correctly in light and
    /// dark mode. While generating, a ProgressView fills the same frame so the
    /// user never sees an empty white square that looks like a finished code.
    private var whiteQRCard: some View {
        ZStack {
            #if canImport(UIKit)
            if store.phase == .ready, let image = store.qrImage {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel("QR code that opens the guest seating page")
            } else {
                ProgressView()
                    .tint(Brand.plum)
                    .accessibilityLabel("Generating QR code")
            }
            #else
            ProgressView().tint(Brand.plum)
            #endif
        }
        .frame(width: 248, height: 248)
        .padding(20)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.black.opacity(0.06))
        )
        .shadow(color: Color.black.opacity(0.10), radius: 18, y: 10)
    }

    private func linkLabel(_ url: URL) -> some View {
        Text(url.absoluteString)
            .scaledFont(size: 12, weight: .medium)
            .foregroundStyle(Brand.textSecondary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .truncationMode(.middle)
            .textSelection(.enabled)
            .accessibilityLabel("Public link: \(url.absoluteString)")
    }

    private var actions: some View {
        VStack(spacing: 12) {
            Button { Task { await store.share() } } label: {
                Label("Share QR Code", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.primaryBrand)
            .disabled(store.phase != .ready)

            Button { store.copyLink() } label: {
                Label("Copy Link", systemImage: "link")
            }
            .buttonStyle(.secondaryOutline)
            .disabled(store.shareURL == nil)

            if let url = store.shareURL {
                Link(destination: url) {
                    Text("Open Guest Page")
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Brand.accent)
                }
                .padding(.top, 2)
            }

            if let feedback = store.copyFeedback {
                Text(feedback)
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Brand.successText)
                    .transition(.opacity)
                    .accessibilityHidden(true) // already announced via VoiceOver
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.copyFeedback)
    }

    /// The host's opt-in for showing tablemates on the guest page. Owner only,
    /// and hidden until the event's current setting has loaded.
    @ViewBuilder
    private var tablematesToggle: some View {
        if store.isOwner, let enabled = store.showTablemates, store.phase == .ready {
            Toggle(isOn: Binding(get: { enabled },
                                 set: { value in Task { await store.setShowTablemates(value) } })) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Show guests who they are sitting with")
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Brand.textPrimary)
                    Text("After finding their table, a guest also sees the names of the others at it. Off by default.")
                        .scaledFont(size: 12)
                        .foregroundStyle(Brand.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Brand.primaryFill)
            .disabled(store.isSavingTablemates)
            .padding(14)
            .brandCard()
        }
    }

    private var privacyNote: some View {
        Text("Anyone with this code or link can search for a guest's seating assignment. Share it only with your event attendees.")
            .scaledFont(size: 12)
            .foregroundStyle(Brand.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }

    private func notice(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .scaledFont(size: 26, weight: .semibold)
                .foregroundStyle(Brand.accent)
                .accessibilityHidden(true)
            Text(title)
                .scaledFont(size: 16, weight: .bold)
                .foregroundStyle(Brand.textPrimary)
            Text(message)
                .scaledFont(size: 14)
                .foregroundStyle(Brand.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .brandCard()
    }
}
