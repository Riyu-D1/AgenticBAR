import AgenticBARCore
import AppKit

let arguments = CommandLine.arguments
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
