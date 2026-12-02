import AgenticBARCore
import AppKit

let arguments = CommandLine.arguments

if let cpuIndex = arguments.firstIndex(of: "--cpu-probe"), cpuIndex + 2 < arguments.count {
    let mode = arguments[cpuIndex + 1]
    let seconds = min(120, max(2, TimeInterval(arguments[cpuIndex + 2]) ?? 10))
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    NSApp.appearance = NSAppearance(named: .darkAqua)

    let controller = TouchBarController()
    _ = controller.setEnabled(true)
    let animating = mode != "idle"
    let sessions = animating ? PreviewFixtures.threeSessions : []
    let selected = sessions.first
    let stats = SessionStatsPlanner.summary(
        sessions: sessions,
        completions: [],
        selectedSession: selected,
        now: Date()
    )
    controller.show(TouchBarController.Input(
        sessions: sessions,
        selectedSessionID: selected?.id,
        approvalSession: nil,
        stats: stats,
        status: animating ? .sessions : .devinNotFound,
        autoCloseSeconds: 60,
        completionEventCount: 0,
        reduceMotion: false
    ))
    if mode == "expanded" || mode == "detail" {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            controller.expandExpandedBar()
            if mode == "detail", let first = sessions.first {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    controller.drillIntoSessionForPreview(first.id)
                }
            }
        }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
        controller.shutdown()
        print("cpu-probe complete: \(mode)")
        fflush(stdout)
        exit(0)
    }
    app.run()
}

if let renderIndex = arguments.firstIndex(of: "--render-previews"), renderIndex + 1 < arguments.count {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    NSApp.appearance = NSAppearance(named: .darkAqua)

    let outputURL = URL(fileURLWithPath: arguments[renderIndex + 1], isDirectory: true)
    do {
        let written = try PreviewRenderer().renderAll(to: outputURL)
        for url in written {
            print("wrote \(url.path)")
        }
        exit(0)
    } catch {
        fputs("render-previews failed: \(error)\n", stderr)
        exit(1)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
