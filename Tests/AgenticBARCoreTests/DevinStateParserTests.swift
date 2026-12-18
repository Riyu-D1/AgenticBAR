import Testing
@testable import AgenticBARCore

struct DevinStateParserTests {
    @Test func waitingApprovalUsesRealDevinCLIPromptText() {
        // Captured from Devin CLI v3000.15.14's tool approval card.
        let buffer = """
         ⏺ Running command
         └ $ touch /tmp/example-probe-file

        ❭ Allow       ← ◼◼◼◼ → Once     Exec(touch)
          Bypass mode
          Deny

        ↑↓ select · ←→ 1-4 scope · e edit · ↵ confirm · esc cancel
        """

        #expect(DevinStateParser.parse(visibleBuffer: buffer) == .waitingApproval)
    }

    @Test func approvalPromptWinsOverOlderWorkingText() {
        let buffer = """
        ⠀⠇ Running tools · 2m (esc twice to interrupt)

        ❭ Allow       ← ◼◼◼◼ → Once     Exec(touch)
          Bypass mode
          Deny

        ↑↓ select · ←→ 1-4 scope · e edit · ↵ confirm · esc cancel
        """

        #expect(DevinStateParser.parse(visibleBuffer: buffer) == .waitingApproval)
    }


    @Test func approvalPromptIsStillDetectedWhenAnotherRowIsSelected() {
        let buffer = """
          Allow
        ❭ Bypass mode
          Deny

        ↑↓ select · ←→ 1-4 scope · e edit · ↵ confirm · esc cancel
        """

        #expect(DevinStateParser.parse(visibleBuffer: buffer) == .waitingApproval)
    }

    @Test func workingUsesInterruptHintFromRealDevinCLI() {
        let buffer = """
         ✓ Ran command · Exited with code 0
         ⏺ Read shell output

        ⠀⠇ Running tools · 2h 2m (esc twice to interrupt)
        ───────────────────────────────────── Example task ─
        ❭ Guide Devin while it works
        ────────────────────────────────────────────────────
        SWE-2.1 Low                             Context: 41%
        """

        #expect(DevinStateParser.parse(visibleBuffer: buffer) == .working)
    }

    @Test func firstEscapeStillCountsAsWorking() {
        let buffer = """
        ⠀⠇ Thinking · 12s (esc again to interrupt)
        ❭ Guide Devin while it works
        """

        #expect(DevinStateParser.parse(visibleBuffer: buffer) == .working)
    }

    @Test func idlePromptHasNoTransientApprovalOrSpinner() {
        // Captured shape from Devin CLI v3000.15.14 after a completed turn.
        let buffer = """
         ✓ touch /tmp/example-probe-file

         Done.

         ⏺ /private/tmp/example
        ───────────────────────────── Create a probe file ─
        ❭ Ask Devin to build features, fix bugs, or work on your code
        ────────────────────────────────────────────────────
        SWE-2.1 Low                              Context: 5%
        """

        #expect(DevinStateParser.parse(visibleBuffer: buffer) == .idle)
    }

    @Test func scatteredPermissionWordsDoNotTriggerApproval() {
        let buffer = """
        The user asked whether Allow or Deny was safer. Bypass mode was mentioned
        in the answer, but no approval card is open. esc cancel appears in this
        explanatory sentence and 1-4 scope is only text.
        """

        #expect(DevinStateParser.parse(visibleBuffer: buffer) == .idle)
    }
}


extension DevinStateParserTests {
    @Test func lastActivityUsesLatestMeaningfulStepAndIgnoresChrome() {
        let buffer = """
         ✓ Ran command · Exited with code 0
         ⏺ Read shell output
        ───────────────────────────── Example task ─
        ❭ Guide Devin while it works
        SWE-2.1 Low                             Context: 41%
        """

        #expect(DevinStateParser.lastActivity(visibleBuffer: buffer) == "⏺ Read shell output")
    }

    @Test func explicitErrorLineMapsToErrorState() {
        #expect(DevinStateParser.parse(visibleBuffer: "Error: terminal command failed") == .error)
    }
}
