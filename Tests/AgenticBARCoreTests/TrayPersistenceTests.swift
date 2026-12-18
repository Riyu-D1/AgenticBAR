import Foundation
import Testing
@testable import AgenticBARCore

struct TrayPersistenceTests {
    @Test func requiredSystemTransitionsRequestTrayReassertion() {
        var received: [TrayReassertionTrigger] = []
        let controller = TrayPersistenceController(
            reassert: { received.append($0) },
            presentationModeReader: { .appWithControlStrip }
        )

        controller.frontmostApplicationDidChange()
        controller.macDidWake()
        controller.screenDidUnlock()
        controller.controlStripDidExpand()
        controller.controlStripDidCollapse()
        controller.expandedModalDidClose()

        #expect(received == [
            .frontmostApplicationDidChange,
            .macDidWake,
            .screenDidUnlock,
            .controlStripDidExpand,
            .controlStripDidCollapse,
            .expandedModalDidClose
        ])
    }

    @Test func heartbeatAndLaunchAlsoReassertBecauseStripTransitionsCanBeSilent() {
        var received: [TrayReassertionTrigger] = []
        let controller = TrayPersistenceController(
            reassert: { received.append($0) },
            presentationModeReader: { .appWithControlStrip }
        )

        controller.handle(.launch)
        controller.handle(.heartbeat)
        controller.handle(.controlStripPresentationDidChange)

        #expect(received == [.launch, .heartbeat, .controlStripPresentationDidChange])
    }

    @Test func disabledPersistenceSuppressesReassertion() {
        var received: [TrayReassertionTrigger] = []
        let controller = TrayPersistenceController(
            reassert: { received.append($0) },
            presentationModeReader: { .appWithControlStrip }
        )
        controller.isEnabled = false

        controller.frontmostApplicationDidChange()
        controller.macDidWake()
        controller.screenDidUnlock()
        controller.controlStripDidExpand()
        controller.controlStripDidCollapse()
        controller.expandedModalDidClose()
        controller.handle(.heartbeat)

        #expect(received.isEmpty)
    }

    @Test func presentationModeTransitionsMapToStripExpandAndCollapseTriggers() {
        #expect(TrayReassertionPlanner.transitionTrigger(
            from: .appWithControlStrip,
            to: .fullControlStrip
        ) == .controlStripDidExpand)
        #expect(TrayReassertionPlanner.transitionTrigger(
            from: .fullControlStrip,
            to: .appWithControlStrip
        ) == .controlStripDidCollapse)
        #expect(TrayReassertionPlanner.transitionTrigger(
            from: .appWithControlStrip,
            to: .functionKeys
        ) == .controlStripPresentationDidChange)
        #expect(TrayReassertionPlanner.transitionTrigger(
            from: .appWithControlStrip,
            to: .appWithControlStrip
        ) == nil)
    }

    @Test func fullControlStripPreferenceValueIsRecognized() {
        #expect(TouchBarPresentationMode(rawPreferenceValue: "fullControlStrip") == .fullControlStrip)
        #expect(TouchBarPresentationMode(rawPreferenceValue: "fullControlStrip").isExpandedControlStrip)
        #expect(!TouchBarPresentationMode(rawPreferenceValue: "appWithControlStrip").isExpandedControlStrip)
        #expect(TouchBarPresentationMode(rawPreferenceValue: "not-a-mode") == .appWithControlStrip)
    }
}
