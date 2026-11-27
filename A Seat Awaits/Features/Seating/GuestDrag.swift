//
//  GuestDrag.swift
//  A Seat Awaits
//
//  Drag a guest from the list and drop them on a table. Offered when the
//  guest list and floor plan are on screen together (the iPhone Duo's inner
//  display, iPad), where it is the fastest way to seat someone and matches the
//  website's editor. On a single-pane display the same job is done with
//  "Seat on Plan" and the guest's detail sheet.
//
//  The payload carries ids only and uses the app's own type, so a guest can't
//  be dropped into another app and a drop from another event is ignored.
//

import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Declared in Info.plist (`UTExportedTypeDeclarations`).
    nonisolated static let seatAwaitsGuest = UTType(exportedAs: "com.aseatawaits.guest")
}

nonisolated struct GuestDragItem: Codable, Transferable, Equatable, Sendable {
    let guestId: String
    let eventId: String

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .seatAwaitsGuest)
    }
}

extension View {
    /// Makes a guest row draggable onto a floor-plan table when `enabled`.
    @ViewBuilder
    func guestDrag(_ guest: Guest, enabled: Bool) -> some View {
        if enabled {
            self.draggable(GuestDragItem(guestId: guest.id, eventId: guest.eventId)) {
                GuestDragPreview(name: guest.name)
            }
        } else {
            self
        }
    }
}

/// The chip that follows the finger while a guest is being dragged.
private struct GuestDragPreview: View {
    let name: String

    var body: some View {
        HStack(spacing: 8) {
            InitialsAvatar(name: name, size: 28)
            Text(name)
                .scaledFont(size: 15, weight: .bold)
                .foregroundStyle(Brand.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Brand.card, in: Capsule())
    }
}
