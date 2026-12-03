import CoreGraphics
import Foundation

/// Computes item widths for the 1085 pt physical Touch Bar. The planner is
/// deliberately conservative about system chrome and spacing, while capping
/// dynamic text so a long model name can never push session content outside
/// the bar. AppKit views consume these values directly; tests exercise the
/// same math without Touch Bar hardware.
public enum TouchBarLayoutPlanner {
    public static let physicalBarWidth: CGFloat = 1_085
    /// Width reserved on the left for the system-modal escape replacement,
    /// measured on the physical bar: the close pill alone renders ~74 pt wide
    /// and the first custom item starts near x=88.
    public static let escapeReserve: CGFloat = 96
    public static let interItemSpacing: CGFloat = 16
    public static let navigationWidth: CGFloat = 44
    /// Slack so a stats string can gain a digit without clipping.
    public static let statsGrowthSlack: CGFloat = 8
    public static let safetyMargin: CGFloat = 8
    public static let minimumScrubberWidth: CGFloat = 180
    public static let minimumDetailWidth: CGFloat = 520
    /// The Touch Bar stats cluster is a summary, not a second menu. Capping it
    /// leaves deterministic room for session rows; if model/context text ever
    /// exceeds the cap the label truncates with an ellipsis instead of pushing
    /// rows or controls off the bar.
    public static let maximumStatsWidth: CGFloat = 260

    public static let sessionRowWidth: CGFloat = 176
    public static let sessionRowHeight: CGFloat = 30
    public static let sessionRowSpacing: CGFloat = 6
    public static let sessionRowMaximumTimeWidth: CGFloat = 56

    private static let rowSymbolX: CGFloat = 8
    private static let rowSymbolWidth: CGFloat = 16
    private static let rowTextX: CGFloat = 29
    private static let rowTextGap: CGFloat = 6
    private static let rowRightPadding: CGFloat = 8
    private static let rowTimeSlack: CGFloat = 6
    private static let rowTextHeight: CGFloat = 14

    public struct ListLayout: Equatable {
        public let scrubberWidth: CGFloat
        public let statsWidth: CGFloat
    }

    public struct DetailLayout: Equatable {
        public let detailWidth: CGFloat
        public let statsWidth: CGFloat
    }

    public struct SessionRowLayout: Equatable {
        public let symbolFrame: CGRect
        public let titleFrame: CGRect
        public let timeFrame: CGRect
    }

    public static func statsWidth(measuredTextWidth: CGFloat) -> CGFloat {
        min(maximumStatsWidth, ceil(measuredTextWidth) + statsGrowthSlack)
    }

    public static func listLayout(measuredStatsTextWidth: CGFloat,
                                  barWidth: CGFloat = physicalBarWidth) -> ListLayout {
        let stats = statsWidth(measuredTextWidth: measuredStatsTextWidth)
        let scrubber = barWidth - escapeReserve - stats - interItemSpacing - safetyMargin
        return ListLayout(scrubberWidth: max(minimumScrubberWidth, scrubber), statsWidth: stats)
    }

    public static func detailLayout(measuredStatsTextWidth: CGFloat,
                                    barWidth: CGFloat = physicalBarWidth) -> DetailLayout {
        let stats = statsWidth(measuredTextWidth: measuredStatsTextWidth)
        let detail = barWidth - escapeReserve - navigationWidth - stats - (2 * interItemSpacing) - safetyMargin
        return DetailLayout(detailWidth: max(minimumDetailWidth, detail), statsWidth: stats)
    }

    /// Width occupied by fully laid out rows before any scrolling is needed.
    public static func sessionRowsContentWidth(count: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        return CGFloat(count) * sessionRowWidth + CGFloat(count - 1) * sessionRowSpacing
    }

    /// Number of rows fully visible inside a scrubber viewport.
    public static func fullyVisibleSessionRowCount(in scrubberWidth: CGFloat,
                                                   rowWidth: CGFloat = sessionRowWidth) -> Int {
        guard scrubberWidth >= rowWidth else { return 0 }
        return Int((scrubberWidth + sessionRowSpacing) / (rowWidth + sessionRowSpacing))
    }

    /// Fits the largest practical number of rows into a paged viewport. Rows
    /// keep the readable 176 pt width whenever possible, but may tighten by at
    /// most ten percent when that exactly avoids clipping a partially visible
    /// row beneath paging controls.
    public static func fittedSessionRowWidth(availableWidth: CGFloat,
                                             sessionCount: Int,
                                             maximumRows: Int = 4) -> CGFloat {
        guard sessionCount > 0, availableWidth > 0 else { return sessionRowWidth }
        let targetRows = max(1, min(sessionCount, maximumRows))
        for rows in stride(from: targetRows, through: 1, by: -1) {
            let width = (availableWidth - CGFloat(rows - 1) * sessionRowSpacing) / CGFloat(rows)
            if width >= sessionRowWidth {
                return sessionRowWidth
            }
            if width >= sessionRowWidth * 0.9 || rows == 1 {
                return max(120, width)
            }
        }
        return sessionRowWidth
    }

    /// Splits one fixed-width scrubber row into non-overlapping symbol, title
    /// and elapsed-time frames. The elapsed time is measured first because it
    /// is the operational value that must remain readable; the title receives
    /// the remainder and AppKit truncates it with an ellipsis.
    public static func sessionRowLayout(itemWidth: CGFloat = sessionRowWidth,
                                        itemHeight: CGFloat = sessionRowHeight,
                                        measuredTimeWidth: CGFloat) -> SessionRowLayout {
        let timeWidth = min(sessionRowMaximumTimeWidth, ceil(measuredTimeWidth) + rowTimeSlack)
        let timeX = itemWidth - rowRightPadding - timeWidth
        let titleWidth = max(0, timeX - rowTextGap - rowTextX)
        let textY = (itemHeight - rowTextHeight) / 2

        return SessionRowLayout(
            symbolFrame: NSRect(
                x: rowSymbolX,
                y: (itemHeight - rowSymbolWidth) / 2,
                width: rowSymbolWidth,
                height: rowSymbolWidth
            ),
            titleFrame: NSRect(x: rowTextX, y: textY, width: titleWidth, height: rowTextHeight),
            timeFrame: NSRect(x: timeX, y: textY, width: timeWidth, height: rowTextHeight)
        )
    }

    /// True when the planned items fit the physical bar, counting the escape
    /// reserve, spacing and safety margin. Used by tests to prevent regressions
    /// that let NSTouchBar drop or overlap items.
    public static func fitsListLayout(measuredStatsTextWidth: CGFloat,
                                      barWidth: CGFloat = physicalBarWidth) -> Bool {
        let layout = listLayout(measuredStatsTextWidth: measuredStatsTextWidth, barWidth: barWidth)
        let total = escapeReserve + layout.scrubberWidth + layout.statsWidth + interItemSpacing + safetyMargin
        return total <= barWidth
    }

    public static func fitsDetailLayout(measuredStatsTextWidth: CGFloat,
                                        barWidth: CGFloat = physicalBarWidth) -> Bool {
        let layout = detailLayout(measuredStatsTextWidth: measuredStatsTextWidth, barWidth: barWidth)
        let total = escapeReserve + navigationWidth + layout.detailWidth + layout.statsWidth + (2 * interItemSpacing) + safetyMargin
        return total <= barWidth
    }
}
