//
//  AutoSeatTests.swift
//  A Seat AwaitsTests
//
//  Pins the Swift port of the website's `planAutoSeating` (shared/autoSeat.ts)
//  so "Seat the remaining N" gives the same draft on both platforms.
//

import Foundation
import Testing
@testable import A_Seat_Awaits

@Suite("Auto-seat")
struct AutoSeatTests {

    private func table(_ id: String, _ name: String, _ capacity: Int?) -> SeatingTable {
        SeatingTable(id: id, eventId: "e", name: name, capacity: capacity, shape: .circle,
                     width: 120, height: 120, positionX: 0, positionY: 0, rotation: 0,
                     isCustom: false, description: nil, createdAt: nil, updatedAt: nil)
    }

    private func guest(_ id: String, table: String? = nil, group: String? = nil,
                       groupName: String? = nil, partner: String? = nil) -> Guest {
        Guest(id: id, eventId: "e", name: id, email: nil, groupId: group, groupName: groupName,
              tableId: table, dietaryPreference: nil, notes: nil, createdAt: nil, updatedAt: nil,
              partnerId: partner)
    }

    private func tableOf(_ plan: AutoSeat.Plan, _ guestId: String) -> String? {
        plan.assignments.first { $0.guestId == guestId }?.tableId
    }

    @Test("Never moves a guest who is already seated")
    func leavesSeatedGuestsAlone() {
        let plan = AutoSeat.plan(guests: [guest("a", table: "t1"), guest("b")],
                                 tables: [table("t1", "Table 1", 4), table("t2", "Table 2", 4)])
        #expect(plan.assignments.contains { $0.guestId == "a" } == false)
        #expect(plan.assignments.count == 1)
        #expect(plan.unplaced == 0)
    }

    @Test("A group that fits one table is kept whole, at the snuggest fit")
    func groupStaysTogether() {
        let guests = (1...4).map { guest("g\($0)", group: "fam") }
        let plan = AutoSeat.plan(guests: guests,
                                 tables: [table("big", "Table 1", 10), table("snug", "Table 2", 4)])
        #expect(Set(plan.assignments.map(\.tableId)) == ["snug"])
        #expect(plan.unplaced == 0)
    }

    @Test("Members already seated pull the rest of their group to that table")
    func groupFollowsSeatedMembers() {
        let guests = [guest("a", table: "t2", group: "fam"), guest("b", group: "fam"), guest("c", group: "fam")]
        let plan = AutoSeat.plan(guests: guests,
                                 tables: [table("t1", "Table 1", 2), table("t2", "Table 2", 8)])
        #expect(tableOf(plan, "b") == "t2")
        #expect(tableOf(plan, "c") == "t2")
    }

    @Test("Groups named only by text (imports) count as groups, ignoring case and spacing")
    func groupByName() {
        let guests = [guest("a", groupName: "Bride's Family"), guest("b", groupName: " bride's family ")]
        let plan = AutoSeat.plan(guests: guests,
                                 tables: [table("t1", "Table 1", 1), table("t2", "Table 2", 2)])
        #expect(tableOf(plan, "a") == "t2")
        #expect(tableOf(plan, "b") == "t2")
    }

    @Test("An unseated guest joins their seated partner when there is room")
    func joinsSeatedPartner() {
        let guests = [guest("a", table: "t2", partner: "b"), guest("b", partner: "a")]
        let plan = AutoSeat.plan(guests: guests,
                                 tables: [table("t1", "Table 1", 8), table("t2", "Table 2", 2)])
        #expect(tableOf(plan, "b") == "t2")
    }

    @Test("A couple is not split while any table can take both")
    func coupleKeptTogether() {
        // One seat at Table 1, two at Table 2: the couple goes to Table 2.
        let guests = [guest("x", table: "t1"), guest("a", partner: "b"), guest("b", partner: "a")]
        let plan = AutoSeat.plan(guests: guests,
                                 tables: [table("t1", "Table 1", 2), table("t2", "Table 2", 2)])
        #expect(tableOf(plan, "a") == "t2")
        #expect(tableOf(plan, "b") == "t2")
    }

    @Test("A couple is split only when no table has two seats left")
    func coupleSplitAsLastResort() {
        let guests = [guest("a", partner: "b"), guest("b", partner: "a")]
        let plan = AutoSeat.plan(guests: guests,
                                 tables: [table("t1", "Table 1", 1), table("t2", "Table 2", 1)])
        #expect(plan.assignments.count == 2)
        #expect(tableOf(plan, "a") != tableOf(plan, "b"))
        #expect(plan.unplaced == 0)
    }

    @Test("A group too big for any table lands on as few tables as possible")
    func bigGroupSpansFewTables() {
        let guests = (1...10).map { guest("g\($0)", group: "fam") }
        let plan = AutoSeat.plan(guests: guests,
                                 tables: [table("t1", "Table 1", 8), table("t2", "Table 2", 8), table("t3", "Table 3", 8)])
        #expect(plan.assignments.count == 10)
        #expect(Set(plan.assignments.map(\.tableId)).count == 2)
    }

    @Test("Reports how many guests could not be seated when seats run out")
    func reportsUnplaced() {
        let guests = (1...5).map { guest("g\($0)") }
        let plan = AutoSeat.plan(guests: guests, tables: [table("t1", "Table 1", 3)])
        #expect(plan.assignments.count == 3)
        #expect(plan.unplaced == 2)
        #expect(plan.openSeats == 3)
    }

    @Test("No tables, or no open seats, seats no one")
    func nothingToDo() {
        #expect(AutoSeat.plan(guests: [guest("a")], tables: []).assignments.isEmpty)
        let full = AutoSeat.plan(guests: [guest("a", table: "t1"), guest("b")], tables: [table("t1", "Table 1", 1)])
        #expect(full.assignments.isEmpty)
        #expect(full.openSeats == 0)
        #expect(full.unplaced == 1)
    }

    @Test("A table without a capacity has no seats to fill (as on the website)")
    func nilCapacityIsNotFilled() {
        let plan = AutoSeat.plan(guests: [guest("a")], tables: [table("t1", "Table 1", nil)])
        #expect(plan.assignments.isEmpty)
        #expect(plan.unplaced == 1)
    }

    @Test("An over-full table counts as zero open seats, not negative")
    func overFullTable() {
        let guests = [guest("a", table: "t1"), guest("b", table: "t1"), guest("c")]
        let plan = AutoSeat.plan(guests: guests, tables: [table("t1", "Table 1", 1), table("t2", "Table 2", 1)])
        #expect(plan.openSeats == 1)
        #expect(tableOf(plan, "c") == "t2")
    }

    @Test("A guest pointing at a table that no longer exists is treated as unseated")
    func danglingTableId() {
        let plan = AutoSeat.plan(guests: [guest("a", table: "gone")], tables: [table("t1", "Table 1", 2)])
        #expect(tableOf(plan, "a") == "t1")
    }

    @Test("Tables fill in natural name order, so Table 2 comes before Table 10")
    func naturalTableOrder() {
        let plan = AutoSeat.plan(guests: [guest("a")],
                                 tables: [table("t10", "Table 10", 4), table("t2", "Table 2", 4)])
        #expect(tableOf(plan, "a") == "t2")
    }

    @Test("The same input always produces the same plan")
    func deterministic() {
        let guests = (1...40).map { i in
            guest("g\(i)", group: i % 3 == 0 ? "grp\(i % 5)" : nil,
                  partner: i % 2 == 0 ? "g\(i - 1)" : (i < 40 ? "g\(i + 1)" : nil))
        }
        let tables = (1...6).map { table("t\($0)", "Table \($0)", 8) }
        let first = AutoSeat.plan(guests: guests, tables: tables)
        for _ in 0..<5 {
            #expect(AutoSeat.plan(guests: guests, tables: tables) == first)
        }
        // No table is ever over-filled and nobody is seated twice.
        var counts: [String: Int] = [:]
        for a in first.assignments { counts[a.tableId, default: 0] += 1 }
        #expect(counts.values.allSatisfy { $0 <= 8 })
        #expect(Set(first.assignments.map(\.guestId)).count == first.assignments.count)
        #expect(first.assignments.count + first.unplaced == 40)
    }

    @Test("Guest rows decode the partner link the website writes")
    func decodesPartner() throws {
        let json = #"{"id":"g1","event_id":"e","name":"A","partner_id":"g2"}"#
        let decoded = try JSONDecoder().decode(Guest.self, from: Data(json.utf8))
        #expect(decoded.partnerId == "g2")
        let bare = try JSONDecoder().decode(Guest.self, from: Data(#"{"id":"g1","event_id":"e","name":"A"}"#.utf8))
        #expect(bare.partnerId == nil)
    }
}
