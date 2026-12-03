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
    @Test @MainActor func everyRowTapRoutesItsOwnSessionIncludingIndexZero() {
        let controller = SessionScrubberController()
        let sessions = PreviewFixtures.qaSixSessions
        controller.update(sessions: sessions, selectedSessionID: sessions.first?.id)
        var routed: [String] = []
        controller.onSessionSelected = { routed.append($0) }

        for index in sessions.indices {
            controller.scrubber(controller.scrubber, didSelectItemAt: index)
        }

        #expect(routed == sessions.map(\.id))
        #expect(routed.first == sessions.first?.id)
    }

    @Test @MainActor func firstRowCanBeTappedRepeatedlyBecauseSelectionIsTransient() {
        let controller = SessionScrubberController()
        let sessions = PreviewFixtures.qaThreeSessions
        controller.update(sessions: sessions, selectedSessionID: sessions.first?.id)
        var routed: [String] = []
        controller.onSessionSelected = { routed.append($0) }

        controller.scrubber(controller.scrubber, didSelectItemAt: 0)
        #expect(controller.scrubber.selectedIndex == -1)
        controller.scrubber(controller.scrubber, didSelectItemAt: 0)

        #expect(routed == [sessions[0].id, sessions[0].id])
    }

    @Test @MainActor func overflowUsesPagingControlsWithoutClippingRows() {
        let controller = SessionScrubberController()
        controller.update(sessions: PreviewFixtures.qaSixSessions, selectedSessionID: nil)
        controller.setPreferredWidth(754)
        controller.containerView.frame = NSRect(x: 0, y: 0, width: 754, height: 30)
        controller.containerView.layoutSubtreeIfNeeded()

        #expect(controller.containerView.trailingInset == 28)
        #expect(controller.containerView.leadingInset == 28)
        #expect(!controller.containerView.showsLeftArrow)
        #expect(controller.containerView.showsRightArrow)
        let layout = controller.scrubber.scrubberLayout as? NSScrubberFlowLayout
        #expect(layout?.itemSize.width == 170)
        #expect(controller.scrubber.frame.width == 698)

        controller.scrubber(controller.scrubber, didChangeVisibleRange: NSRange(location: 2, length: 4))
        #expect(controller.containerView.showsLeftArrow)
        #expect(!controller.containerView.showsRightArrow)
    }

}
