import Foundation
import Testing
@testable import AgenticBARCore

struct TouchBarLayoutPlannerTests {
    @Test func listLayoutFitsPhysicalBarWithLongStatsText() {
        // Worst-case stats text: counts, hours of working time, model, mode, ctx.
        let measured: CGFloat = 430
        #expect(TouchBarLayoutPlanner.fitsListLayout(measuredStatsTextWidth: measured))
        let layout = TouchBarLayoutPlanner.listLayout(measuredStatsTextWidth: measured)
        #expect(layout.scrubberWidth >= TouchBarLayoutPlanner.minimumScrubberWidth)
        #expect(layout.statsWidth == TouchBarLayoutPlanner.maximumStatsWidth)
        #expect(layout.statsWidth < measured) // deliberate cap: the label truncates with an ellipsis
    }

    @Test func detailLayoutFitsPhysicalBarWithCompactStatsText() {
        // The detail page uses the compact cluster (counts + working time);
        // model, mode and context live in the detail subtitle there.
        let measured: CGFloat = 300
        #expect(TouchBarLayoutPlanner.fitsDetailLayout(measuredStatsTextWidth: measured))
        let layout = TouchBarLayoutPlanner.detailLayout(measuredStatsTextWidth: measured)
        #expect(layout.detailWidth >= TouchBarLayoutPlanner.minimumDetailWidth)
    }

    @Test func layoutsFitForRealisticStatsWidth() {
        let measured: CGFloat = 300
        #expect(TouchBarLayoutPlanner.fitsListLayout(measuredStatsTextWidth: measured))
        #expect(TouchBarLayoutPlanner.fitsDetailLayout(measuredStatsTextWidth: measured))
    }
    @Test func listAndDetailLayoutsNeverOverlapAcrossStatsWidths() {
        for measured in stride(from: 0.0, through: 620.0, by: 20.0) {
            #expect(TouchBarLayoutPlanner.fitsListLayout(measuredStatsTextWidth: measured))
            #expect(TouchBarLayoutPlanner.fitsDetailLayout(measuredStatsTextWidth: measured))

            let list = TouchBarLayoutPlanner.listLayout(measuredStatsTextWidth: measured)
            let listTotal = TouchBarLayoutPlanner.escapeReserve + list.scrubberWidth + list.statsWidth
                + TouchBarLayoutPlanner.interItemSpacing + TouchBarLayoutPlanner.safetyMargin
            #expect(listTotal <= TouchBarLayoutPlanner.physicalBarWidth)

            let detail = TouchBarLayoutPlanner.detailLayout(measuredStatsTextWidth: measured)
            let detailTotal = TouchBarLayoutPlanner.escapeReserve + TouchBarLayoutPlanner.navigationWidth
                + detail.detailWidth + detail.statsWidth + (2 * TouchBarLayoutPlanner.interItemSpacing)
                + TouchBarLayoutPlanner.safetyMargin
            #expect(detailTotal <= TouchBarLayoutPlanner.physicalBarWidth)
        }
        #expect(TouchBarLayoutPlanner.statsWidth(measuredTextWidth: 1_000) == TouchBarLayoutPlanner.maximumStatsWidth)
    }

    @Test func sessionRowFramesDoNotOverlapForShortAndLongElapsedTimes() {
        // Widths measured approximately for 59m, 1h03m and 12h40m at the row font.
        for timeWidth in [22.0, 34.0, 43.0] {
            let layout = TouchBarLayoutPlanner.sessionRowLayout(measuredTimeWidth: timeWidth)
            #expect(layout.symbolFrame.maxX <= layout.titleFrame.minX)
            #expect(layout.titleFrame.maxX <= layout.timeFrame.minX)
            #expect(layout.timeFrame.maxX <= TouchBarLayoutPlanner.sessionRowWidth)
            #expect(layout.titleFrame.width >= 0)
            #expect(layout.titleFrame.height == 14)
            #expect(layout.timeFrame.height == 14)
        }
    }

    @Test func pagedRowsTightenExactlyEnoughToAvoidClippingUnderArrows() {
        let width = TouchBarLayoutPlanner.fittedSessionRowWidth(availableWidth: 698, sessionCount: 6)
        #expect(width == 170)
        let contentWidth = (4 * width) + (3 * TouchBarLayoutPlanner.sessionRowSpacing)
        #expect(contentWidth <= 698)
        #expect(width >= TouchBarLayoutPlanner.sessionRowWidth * 0.9)
    }

}
