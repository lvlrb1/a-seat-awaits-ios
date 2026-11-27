//
//  AIConsentSheet.swift
//  A Seat Awaits
//
//  The one-time permission sheet shown before a guest list or floor plan is
//  sent to third-party AI. It says what is sent, who receives it and why, links
//  the privacy policy, and offers a real "no" (and, for typed lists, a way to
//  import without AI at all). See `AIDataConsent` for storage and versioning.
//

import SwiftUI

struct AIConsentSheet: View {
    let kind: AIDataKind
    /// Offered only where the task can finish without AI (a typed or pasted
    /// guest list, which the on-device parser can structure).
    var withoutAITitle: String? = nil
    let onAllow: () -> Void
    var onWithoutAI: (() -> Void)? = nil
    let onDecline: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: "sparkles")
                    .scaledFont(size: 22, weight: .bold)
                    .foregroundStyle(Brand.accent)
                    .frame(width: 48, height: 48)
                    .background(Brand.plumChipFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)

                Text(kind.title)
                    .scaledFont(size: 22, weight: .bold)
                    .foregroundStyle(Brand.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 14) {
                    row(icon: "doc.text", title: "What is sent", text: kind.whatIsSent)
                    row(icon: "building.2", title: "Who receives it",
                        text: "Third-party AI services: \(AIDataConsent.providers).")
                    row(icon: "checkmark.shield", title: "Why", text: kind.purpose)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()

                Text("You can change this anytime in Account, Data & Privacy.")
                    .scaledFont(size: 13)
                    .foregroundStyle(Brand.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    openURL(AccountLinks.privacyPolicy)
                } label: {
                    Text("Read our Privacy Policy")
                        .scaledFont(size: 14, weight: .semibold)
                        .foregroundStyle(Brand.accent)
                        .frame(minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                VStack(spacing: 10) {
                    Button("Allow and Continue", action: onAllow)
                        .buttonStyle(.primaryBrand)
                    if let withoutAITitle, let onWithoutAI {
                        Button(withoutAITitle, action: onWithoutAI)
                            .buttonStyle(.secondaryOutline)
                    }
                    Button(action: onDecline) {
                        Text("Not Now")
                            .scaledFont(size: 16, weight: .semibold)
                            .foregroundStyle(Brand.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 22)
            .padding(.top, 28)
            .padding(.bottom, 20)
            .readableWidth()
        }
        .background(Brand.canvas)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func row(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Brand.accent)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .scaledFont(size: 13, weight: .bold)
                    .foregroundStyle(Brand.textPrimary)
                Text(text)
                    .scaledFont(size: 14)
                    .foregroundStyle(Brand.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    AIConsentSheet(kind: .guestList,
                   withoutAITitle: "Import Without AI",
                   onAllow: {}, onWithoutAI: {}, onDecline: {})
}
