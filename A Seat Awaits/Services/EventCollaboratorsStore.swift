//
//  EventCollaboratorsStore.swift
//  A Seat Awaits
//
//  Backs the per-event Collaborators screen reached from an event's More tab.
//  Unlike the account-wide `CollaboratorsStore`, this is scoped to a single
//  event and adds the *invite* path: the owner can grant a person access by
//  creating a pending invitation through `create_event_invitation_enforced`,
//  the database function the website uses, so the per-event plan limit is
//  enforced server-side. No email is sent (no web/email backend is reachable
//  from the native app); the invitee accepts in-app via the existing pending-
//  invites flow, or the owner shares the generated `{site}/invite/{token}` link.
//
//  Everything flows through the authenticated `SupabaseClient` (PostgREST + RPC,
//  RLS-enforced). No Nuxt/web API, no secrets. See [[collaborators-screen]].
//

import Foundation

@MainActor
@Observable
final class EventCollaboratorsStore {

    let event: Event
    private let supabase: SupabaseClient
    private let siteURL: URL

    /// Active shares first, then pending invitations (each alphabetized). The
    /// owner is not included here — the view renders the owner separately.
    private(set) var collaborators: [EventCollaborator] = []
    private(set) var policy: CollaborationPlanPolicy = .free

    private(set) var isLoading = false
    private(set) var hasLoaded = false
    var errorMessage: String?

    // Row-scoped operation state so one mutation never freezes the whole screen.
    private(set) var isInviting = false
    private(set) var updatingRoleIDs: Set<String> = []
    private(set) var deletingIDs: Set<String> = []
    private(set) var resendingIDs: Set<String> = []

    /// Per-invitation email delivery status (id -> status), surfaced to the owner
    /// via the owner-scoped `invitation_delivery_status` RPC. Never exposes raw
    /// provider errors.
    private(set) var deliveryStatuses: [String: EmailDeliveryStatus] = [:]

    /// The email service backed by the authenticated Supabase client. Sending and
    /// resending invitations runs through trusted edge functions (never Resend).
    @ObservationIgnored
    private lazy var emailService = EmailService(invoker: supabase)

    // Cached authoritative rows backing the current list.
    private var shares: [EventShareRecord] = []
    private var invites: [PendingInvitationRecord] = []
    private var resolvedNames: [String: String] = [:]

    init(event: Event, supabase: SupabaseClient, siteURL: URL) {
        self.event = event
        self.supabase = supabase
        self.siteURL = siteURL
    }

    // MARK: - Derived limits (mirrors the web's per-event check)

    /// Active shares + pending invitations on this event (owner excluded).
    var currentCount: Int { collaborators.count }
    var maxCount: Int { policy.maxCollaboratorsPerEvent }
    var isAtLimit: Bool { maxCount > 0 && currentCount >= maxCount }
    /// True when the plan allows collaboration *and* the event is under its limit.
    var canInviteMore: Bool { policy.isCollaborationEnabled && !isAtLimit }

    var usageLevel: CollaboratorUsageLevel {
        guard maxCount > 0 else { return .normal }
        if currentCount >= maxCount { return .limitReached }
        if currentCount >= maxCount - 1 { return .warning }
        return .normal
    }

    // MARK: - Load

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false; hasLoaded = true }

        do {
            guard let userId = await supabase.currentUser?.id else {
                throw SupabaseError.notAuthenticated
            }
            policy = try await loadPolicy(userId: userId)
            shares = try await loadShares()
            invites = try await loadPendingInvitations(userId: userId)
            // Best-effort: a failed name lookup shouldn't take down the whole
            // screen — rows fall back to showing emails.
            resolvedNames = (try? await resolveNames()) ?? [:]
            rebuild()
        } catch {
            errorMessage = CollaboratorsStore.message(for: error)
        }
    }

    private func loadPolicy(userId: String) async throws -> CollaborationPlanPolicy {
        let rows = try await supabase.select(
            "users",
            query: [
                URLQueryItem(name: "select", value: "id,subscription_tier,subscription_status"),
                URLQueryItem(name: "id", value: "eq.\(userId)"),
            ],
            as: [UserProfile].self)
        guard let profile = rows.first else { return .free }
        return CollaborationPlanPolicy.resolve(
            subscriptionTier: profile.subscriptionTier,
            subscriptionStatus: profile.subscriptionStatus,
            pass: await loadEventPass())
    }

    /// The event's Event Pass, if the signed-in user owns one for it (a
    /// Premium pass grants collaboration). Errors are non-fatal — collaboration
    /// then falls back to the subscription entitlement alone.
    private func loadEventPass() async -> EventPass? {
        do {
            let rows = try await supabase.select(
                "event_passes",
                query: [
                    URLQueryItem(name: "select", value: EventPass.selectColumns),
                    URLQueryItem(name: "event_id", value: "eq.\(event.id)"),
                ],
                as: [EventPass].self)
            return rows.first
        } catch {
            return nil
        }
    }

    private func loadShares() async throws -> [EventShareRecord] {
        try await supabase.select(
            "event_shares",
            query: [
                URLQueryItem(name: "select", value: "id,event_id,email,role,created_at"),
                URLQueryItem(name: "event_id", value: "eq.\(event.id)"),
            ],
            as: [EventShareRecord].self)
    }

    private func loadPendingInvitations(userId: String) async throws -> [PendingInvitationRecord] {
        try await supabase.select(
            "event_invitations",
            query: [
                URLQueryItem(name: "select",
                             value: "id,event_id,inviter_id,invitee_name,invitee_email,role,status,token,created_at"),
                URLQueryItem(name: "inviter_id", value: "eq.\(userId)"),
                URLQueryItem(name: "event_id", value: "eq.\(event.id)"),
                URLQueryItem(name: "status", value: "eq.pending"),
            ],
            as: [PendingInvitationRecord].self)
    }

    /// Resolves display names for the share/invitation emails via the
    /// `resolve_collaborator_names` RPC. Never queries auth.users.
    private func resolveNames() async throws -> [String: String] {
        var seen = Set<String>()
        var emails: [String] = []
        for email in shares.map(\.email) + invites.compactMap(\.inviteeEmail) {
            let key = CollaboratorsOverview.normalize(email: email)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            emails.append(email)
        }
        guard !emails.isEmpty else { return [:] }

        let rows = try await supabase.rpc(
            "resolve_collaborator_names",
            params: ResolveEventNamesParams(p_emails: emails),
            as: [ResolvedCollaboratorName].self)

        var map: [String: String] = [:]
        for row in rows where row.fullName?.nilIfBlank != nil {
            map[CollaboratorsOverview.normalize(email: row.email)] = row.fullName
        }
        return map
    }

    private func rebuild() {
        var entries: [EventCollaborator] = []

        for share in shares {
            let normalized = CollaboratorsOverview.normalize(email: share.email)
            entries.append(EventCollaborator(
                id: share.id,
                eventId: share.eventId,
                displayName: resolvedNames[normalized]?.nilIfBlank ?? share.email,
                email: share.email,
                normalizedEmail: normalized,
                role: CollaboratorRole(dbValue: share.role),
                state: .active))
        }

        for invite in invites {
            let email = invite.inviteeEmail ?? ""
            let normalized = CollaboratorsOverview.normalize(email: email)
            let name = invite.inviteeName?.nilIfBlank
                ?? resolvedNames[normalized]?.nilIfBlank
                ?? (email.isEmpty ? "Invited guest" : email)
            entries.append(EventCollaborator(
                id: invite.id,
                eventId: invite.eventId,
                displayName: name,
                email: email,
                normalizedEmail: normalized,
                role: CollaboratorRole(dbValue: invite.role),
                state: .pending,
                inviteToken: invite.token))
        }

        collaborators = entries.sorted { a, b in
            if a.state != b.state { return a.isActive && b.isPending }
            return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
        }
    }

    // MARK: - Invite

    /// Validates and creates a pending invitation, mirroring the web endpoint:
    /// owner-only (enforced by RLS), per-event plan limit, lowercased email,
    /// `viewer`/`editor` role, a fresh UUID token. Returns the shareable invite
    /// link on success, or nil on validation/transport failure (with
    /// `errorMessage` set). Does NOT send an email.
    @discardableResult
    func invite(name: String, email: String, role: CollaboratorRole) async -> URL? {
        guard !isInviting else { return nil }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedEmail = CollaboratorsOverview.normalize(email: email)

        guard !trimmedName.isEmpty else {
            errorMessage = "Enter the collaborator's name."
            return nil
        }
        guard EmailValidator.isValid(normalizedEmail) else {
            errorMessage = "Enter a valid email address."
            return nil
        }
        guard policy.isCollaborationEnabled else {
            errorMessage = "Your current plan doesn't include collaboration."
            return nil
        }
        guard !isAtLimit else {
            errorMessage = "This event already has the maximum of \(maxCount) collaborators for your \(policy.planDisplayName) plan."
            return nil
        }
        if collaborators.contains(where: { $0.normalizedEmail == normalizedEmail }) {
            errorMessage = "\(email) already has access to this event (or a pending invite)."
            return nil
        }
        guard await supabase.currentUser != nil else {
            errorMessage = "You're signed out. Please sign in again to invite collaborators."
            return nil
        }

        isInviting = true
        defer { isInviting = false }
        errorMessage = nil

        let token = UUID().uuidString.lowercased()
        do {
            // Through the same database function the website uses, so the
            // plan's collaborator cap and duplicate checks are enforced by the
            // server, not only by this screen. It returns the new row's id.
            let invitationId = try await supabase.rpc(
                "create_event_invitation_enforced",
                params: CreateInvitationParams(
                    p_event_id: event.id,
                    p_invitee_name: trimmedName,
                    p_invitee_email: normalizedEmail,
                    p_token: token,
                    p_role: role.dbValue),
                as: String.self)
            let rows = try await supabase.select(
                "event_invitations",
                query: [
                    URLQueryItem(name: "select",
                                 value: "id,event_id,inviter_id,invitee_name,invitee_email,role,status,token,created_at"),
                    URLQueryItem(name: "id", value: "eq.\(invitationId)"),
                ],
                as: [PendingInvitationRecord].self)
            guard let created = rows.first else {
                errorMessage = "The invitation could not be created. Please try again."
                return nil
            }
            invites.append(created)
            rebuild()
            return EventInviteURL.make(base: siteURL, token: created.token ?? token)
        } catch {
            errorMessage = CollaboratorsStore.message(for: error)
            return nil
        }
    }

    /// The shareable `{site}/invite/{token}` link for a pending invitation.
    func inviteLink(for collaborator: EventCollaborator) -> URL? {
        guard collaborator.isPending, let token = collaborator.inviteToken else { return nil }
        return EventInviteURL.make(base: siteURL, token: token)
    }

    // MARK: - Email invitations (edge function path)

    /// Sends a collaboration invitation *email* via the `send-event-invitation`
    /// edge function (the canonical path now that email exists). Performs the same
    /// client-side guard rails for instant feedback, but the server re-enforces
    /// ownership, plan limits, suppression, and dedupe. Reloads the list on
    /// success so the new pending row appears. Returns the safe summary, or nil on
    /// failure (with `errorMessage` set).
    @discardableResult
    func sendEmailInvite(name: String, email: String, role: CollaboratorRole) async -> InvitationSummary? {
        guard !isInviting else { return nil }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedEmail = CollaboratorsOverview.normalize(email: email)

        guard !trimmedName.isEmpty else { errorMessage = "Enter the collaborator's name."; return nil }
        guard EmailValidator.isValid(normalizedEmail) else { errorMessage = "Enter a valid email address."; return nil }
        guard policy.isCollaborationEnabled else { errorMessage = "Your current plan doesn't include collaboration."; return nil }
        guard !isAtLimit else {
            errorMessage = "This event already has the maximum of \(maxCount) collaborators for your \(policy.planDisplayName) plan."
            return nil
        }
        if collaborators.contains(where: { $0.normalizedEmail == normalizedEmail }) {
            errorMessage = "\(email) already has access to this event (or a pending invite)."
            return nil
        }

        isInviting = true
        defer { isInviting = false }
        errorMessage = nil

        do {
            let response = try await emailService.sendInvitation(
                eventId: event.id, inviteeName: trimmedName, inviteeEmail: normalizedEmail, role: role)
            await load() // pull the server-created pending row into the list
            deliveryStatuses[response.invitation.id] = response.invitation.deliveryStatus
            return response.invitation
        } catch {
            errorMessage = friendlyMessage(error)
            return nil
        }
    }

    /// Re-sends a pending invitation email. The server enforces cooldown + limits;
    /// a 429 cooldown surfaces as a friendly message.
    @discardableResult
    func resendInvite(_ collaborator: EventCollaborator) async -> InvitationSummary? {
        guard collaborator.isPending, !resendingIDs.contains(collaborator.id) else { return nil }
        resendingIDs.insert(collaborator.id)
        defer { resendingIDs.remove(collaborator.id) }
        errorMessage = nil
        do {
            let response = try await emailService.resendInvitation(invitationId: collaborator.id)
            deliveryStatuses[response.invitation.id] = response.invitation.deliveryStatus
            return response.invitation
        } catch {
            errorMessage = friendlyMessage(error)
            return nil
        }
    }

    /// Loads owner-scoped delivery statuses for this event's pending invitations.
    func loadDeliveryStatuses() async {
        do {
            let rows = try await supabase.rpc(
                "invitation_delivery_status",
                params: InvitationStatusParams(p_event_id: event.id),
                as: [InvitationDeliveryStatusRow].self)
            var map: [String: EmailDeliveryStatus] = [:]
            for row in rows { map[row.id] = row.deliveryStatus }
            deliveryStatuses = map
        } catch {
            // Non-fatal: status badges simply won't show. Don't disturb the screen.
        }
    }

    func deliveryStatus(for collaborator: EventCollaborator) -> EmailDeliveryStatus? {
        deliveryStatuses[collaborator.id]
    }

    func isResending(_ c: EventCollaborator) -> Bool { resendingIDs.contains(c.id) }

    private func friendlyMessage(_ error: Error) -> String {
        if let edge = error as? EdgeFunctionError { return edge.errorDescription ?? "Something went wrong." }
        return CollaboratorsStore.message(for: error)
    }

    // MARK: - Manage (active shares)

    func changeRole(_ collaborator: EventCollaborator, to newRole: CollaboratorRole) async {
        guard collaborator.isActive,
              collaborator.role != newRole,
              !updatingRoleIDs.contains(collaborator.id) else { return }

        updatingRoleIDs.insert(collaborator.id)
        defer { updatingRoleIDs.remove(collaborator.id) }
        errorMessage = nil

        do {
            let rows = try await supabase.update(
                "event_shares",
                values: ShareRolePatchDTO(role: newRole.dbValue),
                query: CollaboratorMutationQuery.scoped(rowID: collaborator.id, eventID: collaborator.eventId),
                returning: [EventShareRecord].self)
            guard let updated = rows.first else {
                errorMessage = "That collaborator could not be found. Refreshing…"
                await load()
                return
            }
            if let idx = shares.firstIndex(where: { $0.id == updated.id }) { shares[idx] = updated }
            rebuild()
        } catch {
            errorMessage = CollaboratorsStore.message(for: error)
        }
    }

    /// Removes an active collaborator from this event (deletes the share).
    func remove(_ collaborator: EventCollaborator) async {
        guard collaborator.isActive, !deletingIDs.contains(collaborator.id) else { return }
        deletingIDs.insert(collaborator.id)
        defer { deletingIDs.remove(collaborator.id) }
        errorMessage = nil
        do {
            try await supabase.delete(
                "event_shares",
                query: CollaboratorMutationQuery.scoped(rowID: collaborator.id, eventID: collaborator.eventId))
            shares.removeAll { $0.id == collaborator.id }
            rebuild()
        } catch {
            errorMessage = CollaboratorsStore.message(for: error)
        }
    }

    /// Revokes a pending invitation.
    func revoke(_ collaborator: EventCollaborator) async {
        guard collaborator.isPending, !deletingIDs.contains(collaborator.id) else { return }
        deletingIDs.insert(collaborator.id)
        defer { deletingIDs.remove(collaborator.id) }
        errorMessage = nil
        do {
            try await supabase.delete(
                "event_invitations",
                query: CollaboratorMutationQuery.scoped(rowID: collaborator.id, eventID: collaborator.eventId))
            invites.removeAll { $0.id == collaborator.id }
            rebuild()
        } catch {
            errorMessage = CollaboratorsStore.message(for: error)
        }
    }

    func isUpdatingRole(_ c: EventCollaborator) -> Bool { updatingRoleIDs.contains(c.id) }
    func isDeleting(_ c: EventCollaborator) -> Bool { deletingIDs.contains(c.id) }
}

// MARK: - Invite link

/// Builds the canonical invitation accept URL: `{base}/invite/{token}` — the
/// same route the web app serves (`pages/invite/[token].vue`).
nonisolated enum EventInviteURL {
    static func make(base: URL, token: String) -> URL? {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var origin = base.absoluteString
        while origin.hasSuffix("/") { origin.removeLast() }
        guard !origin.isEmpty else { return nil }
        return URL(string: "\(origin)/invite/\(trimmed)")
    }
}

// MARK: - Email validation

/// Minimal, dependency-free email sanity check (matches the web's lenient
/// `z.string().email()` intent — a single `@`, a dotted domain, no spaces).
nonisolated enum EmailValidator {
    static func isValid(_ email: String) -> Bool {
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2,
              !parts[0].isEmpty,
              parts[1].contains("."),
              !parts[1].hasPrefix("."),
              !parts[1].hasSuffix("."),
              !email.contains(" ") else { return false }
        return true
    }
}

// MARK: - Request DTOs

private nonisolated struct ResolveEventNamesParams: Encodable, Sendable {
    let p_emails: [String]
}

private nonisolated struct InvitationStatusParams: Encodable, Sendable {
    let p_event_id: String
}

/// Arguments of `public.create_event_invitation_enforced`.
private nonisolated struct CreateInvitationParams: Encodable, Sendable {
    let p_event_id: String
    let p_invitee_name: String
    let p_invitee_email: String
    let p_token: String
    let p_role: String
}

private nonisolated struct ShareRolePatchDTO: Encodable, Sendable {
    let role: String
}
