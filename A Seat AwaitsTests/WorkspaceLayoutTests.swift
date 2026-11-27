//
//  WorkspaceLayoutTests.swift
//  A Seat AwaitsTests
//
//  The event workspace's pane arrangement across the current iPhone lineup,
//  the iPhone Duo's two displays and its partly folded poses, and iPad.
//  Sizes are the workspace area: screen points minus bars and the header.
//

import CoreGraphics
import Foundation
import Testing
@testable import A_Seat_Awaits

@Suite("Workspace layout")
struct WorkspaceLayoutTests {

    // MARK: Compact width: tabs

    @Test("Every compact-width iPhone gets tabs, with both panes full size",
          arguments: [
            CGSize(width: 390, height: 640),   // iPhone 17e
            CGSize(width: 402, height: 670),   // iPhone 17 / 17 Pro / 18 Pro
            CGSize(width: 420, height: 700),   // iPhone Air
            CGSize(width: 440, height: 750),   // iPhone 18 Pro Max
            CGSize(width: 380, height: 520),   // iPhone Duo outer display (beside its vertical bar)
          ])
    func compactIsTabs(size: CGSize) {
        let layout = WorkspaceLayout.compute(size: size, isRegularWidth: false)
        #expect(layout.arrangement == .tabs)
        #expect(layout.guests == CGRect(origin: .zero, size: size))
        #expect(layout.floorPlan == CGRect(origin: .zero, size: size))
        #expect(layout.divider == nil)
        #expect(layout.showsBothPanes == false)
    }

    @Test("A wide but compact-width workspace (a Pro Max in landscape) still gets tabs")
    func compactLandscapeIsTabs() {
        let layout = WorkspaceLayout.compute(size: CGSize(width: 860, height: 300), isRegularWidth: false)
        #expect(layout.arrangement == .tabs)
    }

    // MARK: Regular width: side by side

    @Test("The iPhone Duo's inner display, opened flat, shows the guest list beside the floor plan")
    func duoInnerFlat() {
        // 951 pt wide minus the trailing vertical bar.
        let size = CGSize(width: 866, height: 560)
        let layout = WorkspaceLayout.compute(size: size, isRegularWidth: true)
        #expect(layout.arrangement == .sideBySide)
        #expect(layout.guests.minX == 0)
        #expect(layout.guests.maxX == layout.floorPlan.minX)
        #expect(layout.floorPlan.maxX == size.width)
        #expect(WorkspaceLayout.guestColumnRange.contains(layout.guests.width))
        // The floor plan gets the larger share.
        #expect(layout.floorPlan.width > layout.guests.width)
        #expect(layout.divider != nil)
    }

    @Test("The guest column stays within its readable range on iPad",
          arguments: [CGFloat(744), 834, 1024, 1194, 1366])
    func guestColumnIsClamped(width: CGFloat) {
        let layout = WorkspaceLayout.compute(size: CGSize(width: width, height: 800), isRegularWidth: true)
        #expect(layout.arrangement == .sideBySide)
        #expect(WorkspaceLayout.guestColumnRange.contains(layout.guests.width))
        #expect(layout.guests.width + layout.floorPlan.width == width)
    }

    // MARK: Regular width: stacked

    @Test("The inner display held upright stacks the floor plan over the guest list")
    func duoInnerUpright() {
        let size = CGSize(width: 669, height: 780)
        let layout = WorkspaceLayout.compute(size: size, isRegularWidth: true)
        #expect(layout.arrangement == .stacked)
        #expect(layout.floorPlan.minY == 0)
        #expect(layout.floorPlan.maxY == layout.guests.minY)
        #expect(layout.guests.maxY == size.height)
        // The list gets the larger share: search, filters and the seated
        // count take a fixed part of its pane.
        #expect(layout.guests.height >= layout.floorPlan.height)
        #expect(layout.floorPlan.height >= 300)
        #expect(layout.guests.width == size.width)
    }

    @Test("Regular width with no room for two panes falls back to tabs")
    func regularButSmallIsTabs() {
        let layout = WorkspaceLayout.compute(size: CGSize(width: 600, height: 500), isRegularWidth: true)
        #expect(layout.arrangement == .tabs)
    }

    // MARK: The fold

    @Test("Partly folded like a book: the split lands on the fold and nothing sits in the crease")
    func bookFold() {
        let size = CGSize(width: 866, height: 560)
        let fold = CGRect(x: 455, y: 0, width: 40, height: 560)
        let layout = WorkspaceLayout.compute(size: size, isRegularWidth: true, division: fold)
        #expect(layout.arrangement == .sideBySide)
        #expect(layout.guests.maxX == fold.minX)
        #expect(layout.floorPlan.minX == fold.maxX)
        #expect(layout.floorPlan.maxX == size.width)
        #expect(layout.guests.intersects(fold) == false)
        #expect(layout.floorPlan.intersects(fold) == false)
        // The crease is the separator, so no extra hairline is drawn.
        #expect(layout.divider == nil)
    }

    @Test("Partly folded like a laptop: floor plan on the upright half, guest list on the flat half")
    func laptopFold() {
        let size = CGSize(width: 669, height: 780)
        let fold = CGRect(x: 0, y: 380, width: 669, height: 40)
        let layout = WorkspaceLayout.compute(size: size, isRegularWidth: true, division: fold)
        #expect(layout.arrangement == .stacked)
        #expect(layout.floorPlan.maxY == fold.minY)
        #expect(layout.guests.minY == fold.maxY)
        #expect(layout.guests.intersects(fold) == false)
        #expect(layout.floorPlan.intersects(fold) == false)
    }

    @Test("A fold that would leave a sliver pane is ignored")
    func foldNearAnEdgeIsIgnored() {
        let size = CGSize(width: 866, height: 560)
        let fold = CGRect(x: 60, y: 0, width: 40, height: 560)
        let layout = WorkspaceLayout.compute(size: size, isRegularWidth: true, division: fold)
        #expect(layout.arrangement == .sideBySide)
        #expect(layout.guests.width >= WorkspaceLayout.guestColumnRange.lowerBound)
    }

    @Test("A fold outside the workspace does not change the layout")
    func foldOutsideIsIgnored() {
        let size = CGSize(width: 866, height: 560)
        let flat = WorkspaceLayout.compute(size: size, isRegularWidth: true)
        let off = WorkspaceLayout.compute(size: size, isRegularWidth: true,
                                          division: CGRect(x: 2000, y: 0, width: 40, height: 560))
        #expect(flat == off)
    }

    @Test("The fold never forces two panes onto a compact-width display")
    func foldIgnoredWhenCompact() {
        let layout = WorkspaceLayout.compute(size: CGSize(width: 380, height: 520), isRegularWidth: false,
                                             division: CGRect(x: 180, y: 0, width: 20, height: 520))
        #expect(layout.arrangement == .tabs)
    }

    // MARK: Robustness

    @Test("Zero and degenerate sizes are safe")
    func degenerateSizes() {
        #expect(WorkspaceLayout.compute(size: .zero, isRegularWidth: true).arrangement == .tabs)
        #expect(WorkspaceLayout.compute(size: CGSize(width: 900, height: 0), isRegularWidth: true).arrangement == .tabs)
    }

    @Test("Folding and unfolding returns exactly the same layout (no drift)")
    func foldUnfoldRoundTrip() {
        let inner = CGSize(width: 866, height: 560)
        let outer = CGSize(width: 380, height: 520)
        let before = WorkspaceLayout.compute(size: inner, isRegularWidth: true)
        _ = WorkspaceLayout.compute(size: outer, isRegularWidth: false)
        let after = WorkspaceLayout.compute(size: inner, isRegularWidth: true)
        #expect(before == after)
    }
}

@Suite("Drag and drop seating")
struct GuestDropTests {

    private func table(_ id: String, capacity: Int?, event: String = "e1") -> SeatingTable {
        SeatingTable(id: id, eventId: event, name: "Table \(id)", capacity: capacity, shape: .circle,
                     width: 120, height: 120, positionX: 0, positionY: 0, rotation: 0,
                     isCustom: false, description: nil, createdAt: nil, updatedAt: nil)
    }

    private func guest(_ id: String, table: String? = nil, event: String = "e1") -> Guest {
        Guest(id: id, eventId: event, name: "Guest \(id)", email: nil, groupId: nil, groupName: nil,
              tableId: table, dietaryPreference: nil, notes: nil, createdAt: nil, updatedAt: nil)
    }

    @Test("An unseated guest dropped on a table with room is seated")
    func seatsWhenRoom() {
        let guests = [guest("g1"), guest("g2", table: "t1")]
        let outcome = SeatingLogic.guestDropOutcome(guestId: "g1", eventId: "e1",
                                                    onto: table("t1", capacity: 8), guests: guests)
        #expect(outcome == .seat(guests[0]))
    }

    @Test("A full table refuses the drop")
    func refusesWhenFull() {
        let guests = [guest("g1"), guest("g2", table: "t1"), guest("g3", table: "t1")]
        let outcome = SeatingLogic.guestDropOutcome(guestId: "g1", eventId: "e1",
                                                    onto: table("t1", capacity: 2), guests: guests)
        #expect(outcome == .tableFull)
    }

    @Test("Dropping a guest on the table they already sit at changes nothing, even when it is full")
    func alreadySeatedHere() {
        let guests = [guest("g1", table: "t1"), guest("g2", table: "t1")]
        let outcome = SeatingLogic.guestDropOutcome(guestId: "g1", eventId: "e1",
                                                    onto: table("t1", capacity: 2), guests: guests)
        #expect(outcome == .alreadySeatedHere)
    }

    @Test("A seated guest can be moved to another table with room")
    func movesBetweenTables() {
        let guests = [guest("g1", table: "t1")]
        let outcome = SeatingLogic.guestDropOutcome(guestId: "g1", eventId: "e1",
                                                    onto: table("t2", capacity: 4), guests: guests)
        #expect(outcome == .seat(guests[0]))
    }

    @Test("A table with no capacity set never fills")
    func noCapacityNeverFull() {
        let guests = (1...40).map { guest("s\($0)", table: "t1") } + [guest("g1")]
        let outcome = SeatingLogic.guestDropOutcome(guestId: "g1", eventId: "e1",
                                                    onto: table("t1", capacity: nil), guests: guests)
        #expect(outcome == .seat(guests.last!))
    }

    @Test("A guest from another event, or one no longer in the list, is ignored")
    func otherEventIgnored() {
        let guests = [guest("g1")]
        #expect(SeatingLogic.guestDropOutcome(guestId: "g1", eventId: "other",
                                              onto: table("t1", capacity: 8), guests: guests) == .notThisEvent)
        #expect(SeatingLogic.guestDropOutcome(guestId: "gone", eventId: "e1",
                                              onto: table("t1", capacity: 8), guests: guests) == .notThisEvent)
    }

    @Test("The drag payload round-trips through its encoded form")
    func payloadRoundTrip() throws {
        let item = GuestDragItem(guestId: "g1", eventId: "e1")
        let decoded = try JSONDecoder().decode(GuestDragItem.self, from: JSONEncoder().encode(item))
        #expect(decoded == item)
    }

    @Test("The dashboard grid pairs events two to a row and keeps an odd one alone")
    func gridRows() {
        let events = (1...5).map { Event(id: "e\($0)", name: "Event \($0)", ownerId: "o") }
        let rows = EventGridRow.rows(events)
        #expect(rows.count == 3)
        #expect(rows[0].first.id == "e1" && rows[0].second?.id == "e2")
        #expect(rows[2].first.id == "e5" && rows[2].second == nil)
        #expect(EventGridRow.rows([]).isEmpty)
    }
}
