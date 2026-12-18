import AgenticBARCore
import AppKit

let arguments = CommandLine.arguments

if let qaIndex = arguments.firstIndex(of: "--touchbar-qa"), qaIndex + 1 < arguments.count {
    let scenario = arguments[qaIndex + 1]
    let seconds: TimeInterval
    if qaIndex + 2 < arguments.count {
        seconds = min(600, max(5, TimeInterval(arguments[qaIndex + 2]) ?? 120))
    } else {
        seconds = 120
    }

    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    NSApp.appearance = NSAppearance(named: .darkAqua)

    let controller = TouchBarController()
    _ = controller.setEnabled(true)

    let sessions: [AgentSession]
    let status: ExpandedContentStatus
    switch scenario {
    case "collapsed":
        sessions = PreviewFixtures.qaThreeSessions
        status = .sessions
    case "list0":
        sessions = []
        status = .devinNotFound
    case "list1":
        sessions = PreviewFixtures.qaOneSession
        status = .sessions
    case "list6":
        sessions = PreviewFixtures.qaSixSessions
        status = .sessions
    default:
        sessions = PreviewFixtures.qaThreeSessions
        status = .sessions
    }

    let selected = sessions.first
    let approval = sessions.first { $0.state == .waitingApproval }
    controller.show(TouchBarController.Input(
        sessions: sessions,
        selectedSessionID: selected?.id,
        approvalSession: approval,
        stats: PreviewFixtures.qaStats(for: sessions),
        status: status,
        autoCloseSeconds: seconds,
        completionEventCount: sessions.isEmpty ? 0 : 1,
        reduceMotion: true
    ))

    if scenario != "collapsed" {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            controller.expandExpandedBar()
        }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
        controller.shutdown()
        print("touchbar-qa complete: \(scenario)")
        fflush(stdout)
        exit(0)
    }
    print("touchbar-qa ready: \(scenario)")
    fflush(stdout)
    app.run()
}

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
