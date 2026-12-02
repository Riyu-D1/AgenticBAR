import AppKit
import Testing
@testable import AgenticBARCore

struct SessionScrubberTests {
    @Test @MainActor func usesNativeMomentumRoundedSelectionAndOverflowIndicators() {
        let controller = SessionScrubberController()

        #expect(controller.scrubber.mode == .free)
        #expect(controller.scrubber.itemAlignment == .leading)
        #expect(controller.scrubber.isContinuous == false)
        #expect(controller.scrubber.showsAdditionalContentIndicators)
        #expect((controller.scrubber.scrubberLayout as? NSScrubberFlowLayout)?.itemSpacing == 6)
        #expect((controller.scrubber.scrubberLayout as? NSScrubberFlowLayout)?.itemSize.height == 30)
    }
}
