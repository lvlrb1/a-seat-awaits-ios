//
//  EventDetailView.swift
//  A Seat Awaits
//
//  The seating workspace for one event: a custom sub-header (event switcher +
//  collaborators) over the Guests list, the Tables floor plan, and the More
//  options. Section 03 of the design spec.
//
//  How the panes are arranged is decided by `WorkspaceLayout` from the size
//  class, the size and the fold: tabs on a compact display, the guest list
//  beside the floor plan where there is room (the iPhone Duo's inner display,
//  iPad), stacked when the inner display is held upright or folded like a
//  laptop. Both panes stay alive in every arrangement and only their frames
//  move, so nothing in progress is lost when the phone folds or unfolds.
//

import SwiftUI

struct EventDetailView: View {
    let event: Event
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var store: SeatingStore
    @State private var selection = 0
    /// The arrangement `WorkspaceLayout` last chose, mirrored here so the
    /// header and toolbar (outside the geometry reader) can follow it.
    @State private var arrangement: WorkspaceArrangement = .tabs
    /// The More options as a sheet, for arrangements with no More tab.
    @State private var showingMore = false
    @State private var showingAddGuest = false
    @State private var showingAddTable = false
    @State private var showingExport = false
    /// Templates sheet with the save-name prompt pre-opened ("Save as Template").
    @State private var showingSaveTemplate = false
    @State private var showingQRCode = false
    @State private var showingCollaborators = false
    @State private var exportingGuestList = false
    @State private var exportedGuestList: ExportedDocument?

    /// The event's Event Pass, if the signed-in user owns one for it (RLS
    /// returns only the purchaser's rows, so collaborators see nothing).
    @State private var eventPass: EventPass?
    @State private var showingPassUpgrade = false
    /// The guest being steered to a seat on the floor plan ("Seat on Floor
    /// Plan" from the Guests tab). Non-nil puts the Tables tab in assign mode.
    @State private var seatingGuest: Guest?

    /// Anything worth putting in a floor-plan PDF.
    private var hasFloorPlan: Bool {
        !store.tables.isEmpty || !store.shapes.isEmpty || !store.rooms.isEmpty
    }

    init(event: Event, supabase: SupabaseClient) {
        self.event = event
        _store = State(initialValue: SeatingStore(event: event, supabase: supabase))
        #if DEBUG
        if DebugLaunch.route.eventName == event.name, let tab = DebugLaunch.route.workspaceTab {
            _selection = State(initialValue: tab)
        }
        #endif
    }

    var body: some View {
        VStack(spacing: 0) {
            workspaceHeader

            if store.isOffline {
                OfflineBanner()
            }

            GeometryReader { geo in
                let layout = WorkspaceLayout.compute(size: geo.size,
                                                     isRegularWidth: horizontalSizeClass == .regular,
                                                     division: Self.activeFold(in: geo))
                ZStack(alignment: .topLeading) {
                    // Both panes are always in the hierarchy; the layout only
                    // moves and shows or hides them. Swapping them in and out
                    // would reset their state on every fold and tab switch.
                    GuestListView(store: store,
                                  dragToSeat: layout.showsBothPanes) { guest in
                        seatingGuest = guest
                        withAnimation(.snappy(duration: 0.2)) { selection = 1 }
                    }
                    .workspacePane(layout.guests,
                                   visible: layout.showsBothPanes || selection == 0)

                    FloorPlanView(store: store,
                                  assigning: seatingGuest,
                                  onFinishAssigning: { seatingGuest = nil })
                    .workspacePane(layout.floorPlan,
                                   visible: layout.showsBothPanes || selection == 1)

                    if !layout.showsBothPanes && selection == 2 {
                        moreTab
                    }

                    if let divider = layout.divider {
                        Brand.hairline
                            .frame(width: divider.width, height: divider.height)
                            .offset(x: divider.minX, y: divider.minY)
                            .accessibilityHidden(true)
                    }
                }
                .onChange(of: layout.arrangement, initial: true) { old, new in
                    arrangement = new
                    if old != new {
                        Analytics.capture(.workspaceLayoutChanged, ["arrangement": new.rawValue])
                    }
                }
            }
        }
        .background(Brand.canvas)
        .undoSnackbar(store.undo)
        // Leaving the Tables tab mid-assign cancels the assign, so a stale
        // "SEATING" banner never greets the planner on their way back.
        .onChange(of: selection) { _, newValue in
            if newValue != 1 && arrangement == .tabs { seatingGuest = nil }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Floor-plan actions on the Tables tab once there's a plan. Editors
            // get a menu (export + save as template); viewers keep the one-tap
            // export button — a single-item menu would just add a tap.
            // Every item is a Label (symbol + title): where the system
            // stands the bar on its side (iPhone Duo) it needs both.
            if (arrangement != .tabs || selection == 1) && hasFloorPlan {
                ToolbarItem(placement: .topBarTrailing) {
                    if store.canEdit {
                        Menu {
                            Button { showingExport = true } label: {
                                Label("Export & Print PDF…", systemImage: "printer")
                            }
                            Button { showingSaveTemplate = true } label: {
                                Label("Save as Template…", systemImage: "square.and.arrow.down")
                            }
                        } label: {
                            Label("Export", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityLabel("Export or save floor plan")
                    } else {
                        Button { showingExport = true } label: {
                            Label("Export", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityLabel("Export floor plan as PDF")
                    }
                }
            }
            if store.canEdit {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { showingAddGuest = true } label: { Label("Add Guest", systemImage: "person.badge.plus") }
                        Button { showingAddTable = true } label: { Label("Add Table", systemImage: "plus.square.on.square") }
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .accessibilityLabel("Add guest or table")
                }
            }
            // With both panes on screen there is no More tab; its options
            // (event details, sharing, exports, collaborators) open as a sheet.
            if arrangement != .tabs {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingMore = true } label: {
                        Label("More", systemImage: "ellipsis.circle")
                    }
                    .accessibilityLabel("Event options")
                }
            }
        }
        .sheet(isPresented: $showingMore) {
            NavigationStack {
                moreTab
                    .navigationTitle(event.name)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingMore = false }
                        }
                    }
            }
            .presentationSizing(.form)
        }
        .sheet(isPresented: $showingAddGuest) { AddGuestView(store: store) }
        .sheet(isPresented: $showingAddTable) { AddTableView(store: store) }
        .sheet(isPresented: $showingExport) {
            ExportFloorPlanSheet(store: store)
        }
        .sheet(isPresented: $showingSaveTemplate) {
            TemplatesView(store: store, promptSaveOnAppear: true)
        }
        .sheet(isPresented: $showingQRCode) {
            if let supabase = appState.supabase {
                QRCodeView(event: event, supabase: supabase,
                           currentUserID: appState.currentUser?.id,
                           baseURL: appState.publicSiteURL)
            }
        }
        .sheet(isPresented: $showingCollaborators) {
            if let supabase = appState.supabase {
                EventCollaboratorsView(
                    event: event, supabase: supabase, siteURL: appState.publicSiteURL,
                    ownerName: appState.currentUser?.displayName ?? "You",
                    ownerEmail: appState.currentUser?.email ?? "")
            }
        }
        #if canImport(UIKit)
        .sheet(item: $exportedGuestList) { doc in
            ShareSheet(items: [doc.url])
        }
        #endif
        .sheet(isPresented: $showingPassUpgrade, onDismiss: {
            Task {
                await loadEventPass()
                // A tier change can unlock feature gates (export, AI import).
                await store.loadEntitlement()
            }
        }) {
            if let supabase = appState.supabase, let tier = eventPass?.passTier {
                PaywallView(supabase: supabase, appState: appState,
                            mode: .upgrade(eventId: event.id, from: tier))
            }
        }
        .overlay {
            if store.isLoading && store.guests.isEmpty && store.tables.isEmpty {
                ProgressView("Loading…")
            }
        }
        .task {
            // Only the first appearance loads; the store keeps the workspace
            // warm across tab switches and re-appearances. Pull-to-refresh on
            // the Guests tab remains the explicit reload.
            if store.guests.isEmpty && store.tables.isEmpty {
                await store.loadAll()
            }
            if eventPass == nil {
                await loadEventPass()
            }
        }
        .onAppear {
            if event.isSample == true {
                Analytics.capture(.sampleEventViewed, ["event_id": event.id])
            }
        }
        .alert("Something went wrong",
               isPresented: Binding(get: { store.errorMessage != nil },
                                    set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    // MARK: - Fold

    /// The fold, when the device is partly folded and the crease crosses the
    /// workspace. The system reports it as an active division region in the
    /// geometry's own coordinate space; flat, closed and fold-less devices
    /// report none.
    private static func activeFold(in geo: GeometryProxy) -> CGRect? {
        if #available(iOS 27.1, *) {
            return geo.reservedRegions(kind: .division).first(where: { $0.isActive })?.frame
        }
        return nil
    }

    // MARK: - Custom workspace sub-header

    private var workspaceHeader: some View {
        VStack(spacing: 8) {
            HStack {
                // The back affordance is provided by the native nav bar.
                Spacer(minLength: 0)
                Text(event.name)
                    .scaledFont(size: 17, weight: .bold)
                    .tracking(-0.2)
                    .foregroundStyle(Brand.textPrimary)
                    .lineLimit(1)
                    // Long names at large text sizes shrink a little before
                    // they truncate.
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                AvatarStack(names: collaboratorNames)
            }
            .frame(height: 40)

            if arrangement == .tabs {
                BrandSegmentedControl(titles: ["Guests", "Tables", "More"], selection: $selection)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 12)
        // Up under the navigation bar, but not sideways: where the system
        // stands its bars on a side edge (iPhone Duo) that strip stays one
        // calm canvas color instead of picking up a band from each row.
        .background(Brand.card, ignoresSafeAreaEdges: .top)
        .overlay(Brand.hairline.frame(height: 1), alignment: .bottom)
    }

    /// Collaborators to show in the avatar stack, sourced from the event's
    /// `event_collaborators` RPC. Falls back to the signed-in planner's name
    /// until the list loads (or if the event has no shares).
    private var collaboratorNames: [String] {
        let names = store.collaborators.map(\.displayName).filter { !$0.isEmpty }
        if !names.isEmpty { return names }
        if let name = appState.currentUser?.displayName, !name.isEmpty {
            return [name]
        }
        return ["Planner"]
    }

    // MARK: - More tab

    private var moreTab: some View {
        ScrollView {
            VStack(spacing: 10) {
                infoRow(icon: "calendar", title: "Event", value: event.name)
                if let date = event.displayDate {
                    infoRow(icon: "clock", title: "Date", value: date)
                }
                if let location = event.location?.nilIfBlank {
                    infoRow(icon: "mappin.and.ellipse", title: "Location", value: location)
                }

                if let pass = eventPass {
                    passCard(pass)
                }
                // Manage who can collaborate on this event. Owner-only: only the
                // owner may invite or change access (enforced by RLS server-side).
                if store.role == .owner {
                    Button {
                        showingCollaborators = true
                    } label: {
                        moreRow(icon: "person.2", title: "Collaborators",
                                trailing: "chevron.right",
                                badge: store.collaborators.count > 1 ? "\(store.collaborators.count - 1)" : nil)
                    }
                    .buttonStyle(.plain)
                }

                // Generate / share the event's guest QR code. Opens the
                // event-specific Share Event screen (no event re-selection);
                // the row is named after the screen it opens.
                Button {
                    showingQRCode = true
                } label: {
                    moreRow(icon: "qrcode", title: "Share Event",
                            trailing: "chevron.right")
                }
                .buttonStyle(.plain)

                // The branded floor-plan PDF (same sheet as the Tables-tab
                // toolbar icon; paid-gated inside). Disabled until the plan
                // has anything to draw.
                Button {
                    showingExport = true
                } label: {
                    moreRow(icon: "printer", title: "Export & Print Floor Plan",
                            trailing: "chevron.right")
                }
                .buttonStyle(.plain)
                .disabled(!hasFloorPlan)
                .opacity(hasFloorPlan ? 1 : 0.5)

                // Export this event's guest list as a CSV via the share sheet.
                // Disabled until there are guests to export.
                Button {
                    Task { await exportGuestList() }
                } label: {
                    moreRow(icon: "square.and.arrow.up", title: "Export Guest List",
                            trailing: exportingGuestList ? nil : "chevron.right",
                            showsProgress: exportingGuestList)
                }
                .buttonStyle(.plain)
                .disabled(store.guests.isEmpty || exportingGuestList)
                .opacity(store.guests.isEmpty ? 0.5 : 1)
            }
            .padding(16)
            .readableWidth(Layout.contentWidth)
        }
        .background(Brand.canvas)
    }

    // MARK: - Event Pass

    /// Loads the event's pass. Errors are non-fatal — the More tab simply
    /// doesn't show a pass card (collaborators and legacy subscribers won't
    /// have one).
    private func loadEventPass() async {
        guard let supabase = appState.supabase else { return }
        do {
            let rows = try await supabase.select(
                "event_passes",
                query: [
                    URLQueryItem(name: "select", value: EventPass.selectColumns),
                    URLQueryItem(name: "event_id", value: "eq.\(event.id)"),
                ],
                as: [EventPass].self)
            eventPass = rows.first
        } catch {
            // Non-fatal: no pass card.
        }
    }

    /// The pass that covers this event: tier, guest cap, AI-import usage, and
    /// the in-place upgrade entry point (display only — caps are enforced
    /// server-side).
    private func passCard(_ pass: EventPass) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "ticket")
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Brand.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Event Pass")
                        .scaledFont(size: 12, weight: .semibold)
                        .foregroundStyle(Brand.textSecondary)
                    Text(pass.tierDisplayName)
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Brand.textPrimary)
                }
                Spacer(minLength: 0)
                if !pass.isActive {
                    Text("Refunded")
                        .scaledFont(size: 11, weight: .bold)
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundStyle(Brand.danger)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Brand.danger.opacity(0.12), in: Capsule())
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Up to \(pass.guestCap.formatted()) guests")
                    .scaledFont(size: 13)
                    .foregroundStyle(Brand.textSecondary)
                if pass.aiImportCap > 0 {
                    Text("AI imports used: \(pass.aiImportsUsed) of \(pass.aiImportCap)")
                        .scaledFont(size: 13)
                        .foregroundStyle(Brand.textSecondary)
                }
            }

            if pass.isActive, let tier = pass.passTier, !tier.upgradeTargets.isEmpty,
               store.role == .owner {
                Button("Upgrade Pass") { showingPassUpgrade = true }
                    .buttonStyle(.secondaryOutline)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private func exportGuestList() async {
        guard !exportingGuestList, !store.guests.isEmpty,
              let supabase = appState.supabase else { return }
        exportingGuestList = true
        defer { exportingGuestList = false }
        do {
            let url = try await GuestListExporter(supabase: supabase).run(event: event, now: Date())
            exportedGuestList = ExportedDocument(url: url)
            Analytics.capture(.guestListExported, ["event_id": event.id])
        } catch {
            store.errorMessage = FriendlyError.message(for: error)
        }
    }

    private func infoRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Brand.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .scaledFont(size: 12, weight: .semibold)
                    .foregroundStyle(Brand.textSecondary)
                Text(value)
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Brand.textPrimary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private func moreRow(icon: String, title: String, trailing: String?,
                         showsProgress: Bool = false, badge: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Brand.accent)
                .frame(width: 28)
            Text(title)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Brand.textPrimary)
            Spacer(minLength: 0)
            if let badge {
                Text(badge)
                    .scaledFont(size: 13, weight: .bold)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(Brand.accent)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(Brand.plumChipFill, in: Capsule())
            }
            if showsProgress {
                ProgressView()
            } else if let trailing {
                Image(systemName: trailing)
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(Brand.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

// MARK: - Pane placement

private extension View {
    /// Places a workspace pane at `frame` and shows or hides it without
    /// removing it from the hierarchy, so its state outlives tab switches and
    /// folds. A hidden pane takes no touches and is invisible to VoiceOver.
    func workspacePane(_ frame: CGRect, visible: Bool) -> some View {
        self
            .frame(width: max(0, frame.width), height: max(0, frame.height))
            .offset(x: frame.minX, y: frame.minY)
            .opacity(visible ? 1 : 0)
            .allowsHitTesting(visible)
            .accessibilityHidden(!visible)
    }
}
