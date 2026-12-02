import CoreGraphics

/// Computes item widths for the 1085 pt physical Touch Bar so the stats
/// cluster is always visible. The stats item sizes to its content and the
/// session scrubber or detail view consumes whatever width remains.
public enum TouchBarLayoutPlanner {
    public static let physicalBarWidth: CGFloat = 1_085
    /// Width reserved on the left for the system-modal escape replacement,
    /// measured on the physical bar: the close pill alone renders ~72 pt wide
    /// and the system adds spacing before the first custom item.
    public static let escapeReserve: CGFloat = 96
    public static let interItemSpacing: CGFloat = 16
    public static let navigationWidth: CGFloat = 38
    /// Slack so the stats text can grow by a few digits without a rebuild.
    public static let statsGrowthSlack: CGFloat = 8
    public static let safetyMargin: CGFloat = 8
    public static let minimumScrubberWidth: CGFloat = 180
    public static let minimumDetailWidth: CGFloat = 520

    public struct ListLayout: Equatable {
        public let scrubberWidth: CGFloat
        public let statsWidth: CGFloat
    }

    public struct DetailLayout: Equatable {
        public let detailWidth: CGFloat
        public let statsWidth: CGFloat
    }

    public static func statsWidth(measuredTextWidth: CGFloat) -> CGFloat {
        measuredTextWidth + statsGrowthSlack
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

    /// True when the planned items fit the physical bar, counting the escape
    /// reserve, spacing and safety margin. Used by tests to prevent regressions
    /// that let NSTouchBar drop the stats item.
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
