//
//  AutoSeat.swift
//  A Seat Awaits
//
//  "Seat the rest": put every unseated guest into an open seat while keeping
//  the people who came together sitting together.
//
//  A line-for-line port of the website's `shared/autoSeat.ts`
//  (`planAutoSeating`), so the same chart seats the same way on both
//  platforms. Deliberately modest: it never moves a guest the host already
//  seated, it only fills seats that are open, and it uses the two signals
//  hosts already give us, the guest's group and their partner link. The result
//  is a sensible first draft the host then adjusts by hand.
//
//  Pure: takes plain rows, returns the assignments to make. If the website's
//  algorithm changes, change this with it (AutoSeatTests pins the behaviour).
//

import Foundation

nonisolated enum AutoSeat {

    struct Assignment: Equatable, Sendable {
        let guestId: String
        let tableId: String
    }

    struct Plan: Equatable, Sendable {
        var assignments: [Assignment]
        /// Guests left unseated because every seat is taken.
        var unplaced: Int
        /// Open seats before the plan, so the UI can say when there are none.
        var openSeats: Int
    }

    /// A couple (or a single guest) that should not be split across tables.
    private typealias Unit = [Guest]

    static func plan(guests: [Guest], tables: [SeatingTable]) -> Plan {
        let tableIds = Set(tables.map(\.id))
        func isSeated(_ g: Guest) -> Bool {
            guard let id = g.tableId else { return false }
            return tableIds.contains(id)
        }

        var remaining: [String: Int] = [:]
        for t in tables { remaining[t.id] = max(0, t.capacity ?? 0) }
        for g in guests where isSeated(g) {
            remaining[g.tableId!, default: 0] -= 1
        }
        for (id, seats) in remaining where seats < 0 { remaining[id] = 0 }

        let openSeats = remaining.values.reduce(0, +)
        let unseated = guests.filter { !isSeated($0) }
        let byId = Dictionary(guests.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        func groupKey(_ g: Guest) -> String? {
            if let id = g.groupId, !id.isEmpty { return id }
            if let name = g.groupName, !name.isEmpty {
                return "name:" + name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            }
            return nil
        }

        var assignments: [Assignment] = []
        var placed = Set<String>()
        func seat(_ g: Guest, _ tableId: String) {
            assignments.append(Assignment(guestId: g.id, tableId: tableId))
            placed.insert(g.id)
            remaining[tableId, default: 0] -= 1
        }

        // Tables in a stable, human order so the same chart always seats the
        // same way.
        let ordered = stableSorted(tables) { natural($0.name, $1.name) }

        /// Smallest table that fits `size`, preferring ones in `preferred`.
        func bestFit(_ size: Int, _ preferred: Set<String>?) -> String? {
            var best: String?
            var bestScore = Int.max
            for t in ordered {
                let seats = remaining[t.id] ?? 0
                if seats < size { continue }
                // Prefer the group's own table, then the snuggest fit.
                let score = (preferred?.contains(t.id) == true ? 0 : 10_000) + (seats - size)
                if score < bestScore {
                    best = t.id
                    bestScore = score
                }
            }
            return best
        }

        func mostRoom(_ preferred: Set<String>?) -> String? {
            var best: String?
            var bestSeats = 0
            for t in ordered {
                let open = remaining[t.id] ?? 0
                let seats = open + (preferred?.contains(t.id) == true ? 10_000 : 0)
                if open > 0 && seats > bestSeats {
                    best = t.id
                    bestSeats = seats
                }
            }
            return best
        }

        /// Build partner units from a list of unseated guests.
        func toUnits(_ members: [Guest]) -> [Unit] {
            let inList = Set(members.map(\.id))
            var used = Set<String>()
            var units: [Unit] = []
            for g in members {
                if used.contains(g.id) { continue }
                used.insert(g.id)
                if let partnerId = g.partnerId, let partner = byId[partnerId],
                   inList.contains(partner.id), !used.contains(partner.id) {
                    used.insert(partner.id)
                    units.append([g, partner])
                } else {
                    units.append([g])
                }
            }
            return units
        }

        // A guest whose partner is already seated joins them when there is room.
        for g in unseated {
            if let partnerId = g.partnerId, let partner = byId[partnerId], isSeated(partner),
               let tableId = partner.tableId, (remaining[tableId] ?? 0) > 0 {
                seat(g, tableId)
            }
        }

        /// The roomiest table that can still take `size` guests.
        func mostRoomFor(_ size: Int) -> String? {
            var best: String?
            var bestSeats = 0
            for t in ordered {
                let seats = remaining[t.id] ?? 0
                if seats >= size && seats > bestSeats {
                    best = t.id
                    bestSeats = seats
                }
            }
            return best
        }

        func placeUnits(_ units: [Unit], _ preferred: Set<String>?) {
            // Whole party at one table when any table can take it.
            let members = units.flatMap { $0 }
            if let whole = bestFit(members.count, preferred) {
                for g in members { seat(g, whole) }
                return
            }
            // Otherwise fill the roomiest table with as many couples and
            // singles as fit, then the next, so the party lands on as few
            // tables as possible.
            var queue = stableSorted(units) { $0.count > $1.count }
            while !queue.isEmpty {
                guard let tableId = mostRoom(preferred) else { return }
                var seats = remaining[tableId] ?? 0
                var placedAny = false
                var i = 0
                while i < queue.count {
                    let unit = queue[i]
                    if unit.count <= seats {
                        for g in unit { seat(g, tableId) }
                        seats -= unit.count
                        queue.remove(at: i)
                        placedAny = true
                    } else {
                        i += 1
                    }
                }
                if placedAny { continue }
                // Only couples remain and this table has a single seat. Keep
                // the couple together elsewhere if any table has room for
                // both, and split them only when no table does.
                let unit = queue.removeFirst()
                if let together = mostRoomFor(unit.count) {
                    for g in unit { seat(g, together) }
                } else {
                    seat(unit[0], tableId)
                    if unit.count > 1 { queue.insert(Array(unit.dropFirst()), at: 0) }
                }
            }
        }

        // Groups, largest first, so big families claim whole tables before
        // the leftovers are used to fill gaps.
        var groupOrder: [String] = []
        var groups: [String: [Guest]] = [:]
        var loners: [Guest] = []
        for g in unseated {
            if placed.contains(g.id) { continue }
            guard let key = groupKey(g) else {
                loners.append(g)
                continue
            }
            if groups[key] == nil { groupOrder.append(key) }
            groups[key, default: []].append(g)
        }

        func groupTables(_ key: String) -> Set<String> {
            Set(guests.filter { isSeated($0) && groupKey($0) == key }.compactMap(\.tableId))
        }

        let sortedGroups = stableSorted(groupOrder) { a, b in
            let la = groups[a]?.count ?? 0, lb = groups[b]?.count ?? 0
            if la != lb { return la > lb }
            return natural(a, b)
        }
        for key in sortedGroups {
            let members = (groups[key] ?? []).filter { !placed.contains($0.id) }
            let preferred = groupTables(key)
            // Members already at a table pull the rest of the group toward it.
            placeUnits(toUnits(members), preferred.isEmpty ? nil : preferred)
        }

        // Guests with no group fill what is left, couples kept together.
        for unit in stableSorted(toUnits(loners), by: { $0.count > $1.count }) {
            placeUnits([unit], nil)
        }

        return Plan(assignments: assignments,
                    unplaced: unseated.count - placed.count,
                    openSeats: openSeats)
    }

    // MARK: Helpers

    /// "Table 2" before "Table 10", ignoring case and accents: the same order
    /// as the website's `localeCompare(…, { numeric: true, sensitivity: 'base' })`.
    private static func natural(_ a: String, _ b: String) -> Bool {
        a.compare(b, options: [.numeric, .caseInsensitive, .diacriticInsensitive]) == .orderedAscending
    }

    /// A stable sort (JavaScript's `sort` is stable and the plan relies on it;
    /// Swift's makes no such promise).
    private static func stableSorted<T>(_ items: [T], by areInIncreasingOrder: (T, T) -> Bool) -> [T] {
        items.enumerated().sorted { lhs, rhs in
            if areInIncreasingOrder(lhs.element, rhs.element) { return true }
            if areInIncreasingOrder(rhs.element, lhs.element) { return false }
            return lhs.offset < rhs.offset
        }.map(\.element)
    }
}
