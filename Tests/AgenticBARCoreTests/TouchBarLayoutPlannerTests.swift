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
        #expect(layout.statsWidth > measured)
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
}
