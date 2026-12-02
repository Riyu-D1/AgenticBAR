import Testing
@testable import AgenticBARCore

struct DevinProcessScannerTests {
    @Test func parsesInteractiveSessionsAndIgnoresACPChildren() {
        let output = """
         7952 ttys100 devin            devin --model swe-2-1-max -- Read the task file
         7972 ttys100 devin            /Users/example/.local/bin/devin acp --process-model=in-process
         81975 ttys102 devin            devin
         81976 ttys102 devin            devin acp --process-model=in-process
        """

        let scan = DevinProcessScanner.parse(psOutput: output)
        #expect(scan.interactiveCount == 2)
        #expect(scan.interactiveTTYs == ["/dev/ttys100", "/dev/ttys102"])
        #expect(scan.hasInteractiveDevinProcess)
    }

    @Test func ignoresSubcommandsAndPrintMode() {
        let output = """
          100 ??       devin            devin list
          101 ??       devin            devin acp --process-model=in-process
          102 ??       devin            devin -p fix this
          103 ??       devin            devin --print fix this
          104 ??       devin            devin --cloud
        """

        let scan = DevinProcessScanner.parse(psOutput: output)
        #expect(scan.interactiveCount == 1)
    }

    @Test func detachedInteractiveProcessStillCounts() {
        let output = " 11199 ??       devin            devin --permission-mode normal -- run tests"
        let scan = DevinProcessScanner.parse(psOutput: output)
        #expect(scan.interactiveCount == 1)
        #expect(scan.interactiveTTYs.isEmpty)
    }

    @Test func extractsPidAndModelByTTYButNeverProcessAgeAsWorkingTime() {
        let output = """
         7952 ttys100 12:34 devin            devin --model swe-2.1-max -- Read the task file
         81975 ttys102 1-02:03:04 devin       devin --model=opus --cloud
        """

        let scan = DevinProcessScanner.parse(psOutput: output)

        // ps etime is process wall-clock age, not work time. The scanner must
        // not surface it as session metadata at all.
        #expect(scan.metadataByTTY["/dev/ttys100"]?.pid == 7952)
        #expect(scan.metadataByTTY["/dev/ttys100"]?.modelName == "swe-2.1-max")
        #expect(scan.metadataByTTY["/dev/ttys102"]?.pid == 81975)
        #expect(scan.metadataByTTY["/dev/ttys102"]?.modelName == "opus")
        #expect(scan.interactiveProcessKeys == [
            DevinProcessScanner.processKey(pid: 7952, tty: "/dev/ttys100"),
            DevinProcessScanner.processKey(pid: 81975, tty: "/dev/ttys102")
        ])
    }

    @Test func elapsedTimeParserSupportsPsShapes() {
        #expect(DevinProcessScanner.parseElapsedSeconds("12:34") == 754)
        #expect(DevinProcessScanner.parseElapsedSeconds("02:03:04") == 7_384)
        #expect(DevinProcessScanner.parseElapsedSeconds("1-02:03:04") == 93_784)
        #expect(DevinProcessScanner.parseElapsedSeconds("bad") == nil)
    }

    @Test func interactiveCommandRecognition() {
        #expect(DevinProcessScanner.isInteractiveDevinCommand("devin"))
        #expect(DevinProcessScanner.isInteractiveDevinCommand("devin --model swe-2-1-low -- test"))
        #expect(DevinProcessScanner.isInteractiveDevinCommand("/opt/devin/bin/devin --cloud"))
        #expect(!DevinProcessScanner.isInteractiveDevinCommand("devin acp --process-model=in-process"))
        #expect(!DevinProcessScanner.isInteractiveDevinCommand("devin list"))
        #expect(!DevinProcessScanner.isInteractiveDevinCommand("notdevin -- test"))
    }
}
