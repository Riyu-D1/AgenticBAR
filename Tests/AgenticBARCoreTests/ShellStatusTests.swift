import Foundation
import Testing
@testable import AgenticBARCore

struct ShellStatusTests {
    @Test func statusPrefersSessionsOverMissingDevinOrTouchBar() {
        let withSessions = snapshot(sessionCount: 2, devinCLIInstalled: false, touchBar: .noHardware)
        #expect(ShellCopy.statusTitle(for: withSessions) == "2 Devin sessions")
        #expect(ShellCopy.touchBarDetail(for: withSessions) == "This Mac has no Touch Bar. Sessions stay in the menu.")
        #expect(!ShellCopy.openTouchBarEnabled(for: withSessions))
    }

    @Test func oneSessionUsesTheSingularTitle() {
        #expect(ShellCopy.statusTitle(for: snapshot(sessionCount: 1)) == "1 Devin session")
    }

    @Test func missingDevinCLIIsExplicit() {
        let missing = snapshot(devinCLIInstalled: false, devinProcessSeen: false)
        #expect(ShellCopy.statusTitle(for: missing) == "Devin CLI is not installed")
        #expect(ExpandedContentStatus.devinNotInstalled.message == "Devin CLI is not installed")
    }

    @Test func runningDevinWithoutAVisibleSessionIsNotTreatedAsMissing() {
        let running = snapshot(devinCLIInstalled: true, devinProcessSeen: true)
        #expect(ShellCopy.statusTitle(for: running) == "Devin is running, no session visible yet")
        #expect(ExpandedContentStatus.empty.message.contains("running"))
    }

    @Test func waitingForDevinWhenTheCLIExists() {
        #expect(ShellCopy.statusTitle(for: snapshot()) == "Waiting for a Devin session")
        #expect(ExpandedContentStatus.devinNotFound.message.contains("Terminal"))
    }

    @Test func pauseAndTerminalErrorsOutrankTheIdleCopy() {
        #expect(ShellCopy.statusTitle(for: snapshot(isPaused: true, sessionCount: 3)) == "AgenticBAR is paused")
        let blocked = snapshot(permissionMessage: "Terminal Automation permission needed", sessionCount: 1)
        #expect(ShellCopy.statusTitle(for: blocked) == "Terminal Automation permission needed")
    }

    @Test func touchBarOpenControlFollowsHardwareAndPause() {
        #expect(ShellCopy.openTouchBarEnabled(for: snapshot(touchBar: .available)))
        #expect(!ShellCopy.openTouchBarEnabled(for: snapshot(isPaused: true, touchBar: .available)))
        #expect(!ShellCopy.openTouchBarEnabled(for: snapshot(touchBar: .unsupportedSystem)))
        #expect(ShellCopy.touchBarDetail(for: snapshot(touchBar: .unsupportedSystem))?.contains("unavailable") == true)
        #expect(ShellCopy.touchBarDetail(for: snapshot(touchBar: .available)) == nil)
    }

    @Test func accessibilityActionAppearsOnlyWhenApprovalsCannotBeSent() {
        #expect(ShellCopy.showsAccessibilityAction(for: snapshot(accessibilityTrusted: false)))
        #expect(!ShellCopy.showsAccessibilityAction(for: snapshot(accessibilityTrusted: true)))
        #expect(!ShellCopy.showsAccessibilityAction(for: snapshot(isPaused: true, accessibilityTrusted: false)))
    }

    @Test func touchBarHardwareUsesTheInjectedProbe() {
        #expect(TouchBarHardware.isPresent(serviceExists: { $0 == "DFRDisplay" }))
        #expect(!TouchBarHardware.isPresent(serviceExists: { _ in false }))
    }

    @Test func touchBarAvailabilityTreatsMissingHardwareAsTheWholeAnswer() {
        #expect(TouchBarAvailability.resolve(hardwarePresent: false, systemSupported: true) == .noHardware)
        #expect(TouchBarAvailability.resolve(hardwarePresent: true, systemSupported: false) == .unsupportedSystem)
        #expect(TouchBarAvailability.resolve(hardwarePresent: true, systemSupported: true) == .available)
    }

    @Test func devinCLICheckUsesPATHAndTheUsualInstallDirectories() {
        let home = "/tmp/agenticbar-home"
        #expect(DevinCLI.isInstalled(path: "/opt/example/bin:/usr/bin", homeDirectory: home, isExecutable: { $0 == "/opt/example/bin/devin" }))
        #expect(DevinCLI.isInstalled(path: "/usr/bin", homeDirectory: home, isExecutable: { $0 == "\(home)/.local/bin/devin" }))
        #expect(DevinCLI.isInstalled(path: "/usr/bin", homeDirectory: home, isExecutable: { $0 == "/opt/homebrew/bin/devin" }))
        #expect(!DevinCLI.isInstalled(path: "/usr/bin", homeDirectory: home, isExecutable: { _ in false }))
    }

    @Test @MainActor func settingsKeepThePollIntervalTheyWereOpenedWith() {
        let model = AgenticBarSettingsModel(
            config: AgenticBarConfig(pollIntervalSeconds: 2),
            launchAtLogin: false
        )
        var saved: AgenticBarConfig?
        model.onChange = { config, _ in saved = config }
        model.animationsEnabled = false
        #expect(saved?.pollIntervalSeconds == 2)
        #expect(saved?.animationsEnabled == false)
    }

    private func snapshot(isPaused: Bool = false,
                          accessibilityTrusted: Bool = true,
                          permissionMessage: String? = nil,
                          sessionCount: Int = 0,
                          devinCLIInstalled: Bool = true,
                          devinProcessSeen: Bool = false,
                          touchBar: TouchBarAvailability = .available) -> ShellSnapshot {
        ShellSnapshot(
            isPaused: isPaused,
            accessibilityTrusted: accessibilityTrusted,
            permissionMessage: permissionMessage,
            sessionCount: sessionCount,
            devinCLIInstalled: devinCLIInstalled,
            devinProcessSeen: devinProcessSeen,
            touchBar: touchBar
        )
    }
}
