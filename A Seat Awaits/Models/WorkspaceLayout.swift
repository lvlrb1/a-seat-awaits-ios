//
//  WorkspaceLayout.swift
//  A Seat Awaits
//
//  Decides how the event workspace arranges its two working panes, the guest
//  list and the floor plan, for the space it has been given.
//
//  The answer depends only on size class, size and the fold, never on a device
//  model or orientation check:
//
//   - `tabs`        Compact width (every iPhone in portrait, the iPhone Duo's
//                   outer display, a narrow iPad split). One pane at a time,
//                   switched by the Guests / Tables / More control.
//   - `sideBySide`  Regular width with room for both (the iPhone Duo's inner
//                   display opened flat, iPad). Guest list leading, floor plan
//                   trailing, like the website's editor.
//   - `stacked`     Regular width but too narrow to share (the inner display
//                   held upright). Floor plan on top, guest list below.
//
//  When the iPhone Duo is partly folded the system reports the fold as an
//  active division region. The split then lands exactly on the fold, so no
//  row or table sits in the crease and each half of the phone holds one pane.
//
//  It is a pure function so the rules can be unit-tested. The workspace keeps
//  both panes alive in every arrangement and only moves their frames, which is
//  what lets an in-progress seating chart (selection, zoom, scroll position,
//  search, an open sheet) survive folding and unfolding.
//

import CoreGraphics

nonisolated enum WorkspaceArrangement: String, Equatable, Sendable {
    case tabs
    case sideBySide = "side_by_side"
    case stacked
}

nonisolated struct WorkspaceLayout: Equatable, Sendable {
    let arrangement: WorkspaceArrangement
    /// Frame of the guest list, in the workspace's coordinate space.
    let guests: CGRect
    /// Frame of the floor plan, in the workspace's coordinate space.
    let floorPlan: CGRect
    /// Hairline between the panes. Nil in `tabs`, and nil when the fold itself
    /// separates them.
    let divider: CGRect?

    /// True when both panes are on screen at once.
    var showsBothPanes: Bool { arrangement != .tabs }

    // MARK: Tuning

    /// Narrowest workspace that shows the panes side by side. Below this a
    /// regular-width workspace stacks them (or falls back to tabs).
    static let minSideBySideWidth: CGFloat = 700
    /// Shortest workspace that stacks the panes; shorter falls back to tabs.
    static let minStackedHeight: CGFloat = 720
    /// Guest list column: a share of the width, kept within a readable range.
    static let guestColumnFraction: CGFloat = 0.38
    static let guestColumnRange: ClosedRange<CGFloat> = 320...420
    /// Share of the height the floor plan takes when stacked. A little under
    /// half: the guest list spends a fixed part of its pane on search, filters
    /// and the seated count, so it needs the larger share to show rows.
    static let stackedFloorPlanFraction: CGFloat = 0.48
    /// A pane is never placed in a sliver beside the fold narrower than this.
    static let minPaneExtent: CGFloat = 240

    // MARK: Compute

    /// - Parameters:
    ///   - size: The workspace's size (inside safe areas, below its header).
    ///   - isRegularWidth: Horizontal size class is regular.
    ///   - division: The active fold region in the workspace's coordinate
    ///     space, if the device is partly folded. Nil when flat or absent.
    static func compute(size: CGSize, isRegularWidth: Bool, division: CGRect? = nil) -> WorkspaceLayout {
        let bounds = CGRect(origin: .zero, size: size)
        let tabs = WorkspaceLayout(arrangement: .tabs, guests: bounds, floorPlan: bounds, divider: nil)
        guard isRegularWidth, size.width > 0, size.height > 0 else { return tabs }

        // A fold that actually crosses the workspace decides the split.
        if let fold = division?.intersection(bounds), !fold.isNull, !fold.isEmpty {
            let isVerticalFold = fold.height >= fold.width
            if isVerticalFold,
               fold.minX >= minPaneExtent, size.width - fold.maxX >= minPaneExtent {
                return WorkspaceLayout(
                    arrangement: .sideBySide,
                    guests: CGRect(x: 0, y: 0, width: fold.minX, height: size.height),
                    floorPlan: CGRect(x: fold.maxX, y: 0, width: size.width - fold.maxX, height: size.height),
                    divider: nil)
            }
            if !isVerticalFold,
               fold.minY >= minPaneExtent, size.height - fold.maxY >= minPaneExtent {
                return WorkspaceLayout(
                    arrangement: .stacked,
                    guests: CGRect(x: 0, y: fold.maxY, width: size.width, height: size.height - fold.maxY),
                    floorPlan: CGRect(x: 0, y: 0, width: size.width, height: fold.minY),
                    divider: nil)
            }
        }

        if size.width >= minSideBySideWidth {
            let column = min(max(size.width * guestColumnFraction, guestColumnRange.lowerBound),
                             guestColumnRange.upperBound).rounded()
            return WorkspaceLayout(
                arrangement: .sideBySide,
                guests: CGRect(x: 0, y: 0, width: column, height: size.height),
                floorPlan: CGRect(x: column, y: 0, width: size.width - column, height: size.height),
                divider: CGRect(x: column - 0.5, y: 0, width: 1, height: size.height))
        }

        if size.height >= minStackedHeight {
            let top = (size.height * stackedFloorPlanFraction).rounded()
            return WorkspaceLayout(
                arrangement: .stacked,
                guests: CGRect(x: 0, y: top, width: size.width, height: size.height - top),
                floorPlan: CGRect(x: 0, y: 0, width: size.width, height: top),
                divider: CGRect(x: 0, y: top - 0.5, width: size.width, height: 1))
        }

        return tabs
    }
}
