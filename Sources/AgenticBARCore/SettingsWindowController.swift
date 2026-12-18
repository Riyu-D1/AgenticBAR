import AppKit
import SwiftUI

public final class AgenticBarSettingsModel: ObservableObject {
    @Published public var hotKey: String {
        didSet { emitIfReady() }
    }
    @Published public var autoCloseSeconds: Double {
        didSet { emitIfReady() }
    }
    @Published public var animationsEnabled: Bool {
        didSet { emitIfReady() }
    }
    @Published public var launchAtLogin: Bool {
        didSet { emitIfReady() }
    }

    public var onChange: ((AgenticBarConfig, Bool) -> Void)?
    private let pollIntervalSeconds: TimeInterval
    private var isReady = false

    public init(config: AgenticBarConfig, launchAtLogin: Bool) {
        self.pollIntervalSeconds = config.pollIntervalSeconds
        self.hotKey = config.openTouchBarHotKey
        self.autoCloseSeconds = config.expandedAutoCloseSeconds
        self.animationsEnabled = config.animationsEnabled
        self.launchAtLogin = launchAtLogin
        isReady = true
    }

    private func emitIfReady() {
        guard isReady else { return }
        let config = AgenticBarConfig(
            pollIntervalSeconds: pollIntervalSeconds,
            openTouchBarHotKey: hotKey,
            expandedAutoCloseSeconds: autoCloseSeconds,
            animationsEnabled: animationsEnabled
        ).normalized()
        onChange?(config, launchAtLogin)
    }
}

public struct AgenticBarSettingsView: View {
    @ObservedObject public var model: AgenticBarSettingsModel
    public var touchBarDetail: String?

    public init(model: AgenticBarSettingsModel, touchBarDetail: String? = nil) {
        self.model = model
        self.touchBarDetail = touchBarDetail
    }

    public var body: some View {
        Form {
            if let touchBarDetail {
                Section {
                    Text(touchBarDetail)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Section("Touch Bar") {
                TextField("Open shortcut", text: $model.hotKey)
                    .textFieldStyle(.roundedBorder)
                LabeledContent("Auto-close after") {
                    HStack {
                        Slider(value: $model.autoCloseSeconds, in: 3...60, step: 1)
                        Text("\(Int(model.autoCloseSeconds))s")
                            .monospacedDigit()
                            .frame(width: 34, alignment: .trailing)
                    }
                }
                Toggle("Animations", isOn: $model.animationsEnabled)
            }
            Section("Startup") {
                Toggle("Launch at login", isOn: $model.launchAtLogin)
            }
            Section {
                Text("Shortcuts look like ctrl+opt+D. Allow, Always, and Reject need Accessibility permission, and they run only after you choose them.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .padding(20)
        .frame(width: 460)
    }
}

public final class SettingsWindowController: NSWindowController {
    public init(config: AgenticBarConfig,
                launchAtLogin: Bool,
                touchBarDetail: String? = nil,
                onChange: @escaping (AgenticBarConfig, Bool) -> Void) {
        let model = AgenticBarSettingsModel(config: config, launchAtLogin: launchAtLogin)
        model.onChange = onChange
        let hosting = NSHostingController(
            rootView: AgenticBarSettingsView(model: model, touchBarDetail: touchBarDetail)
        )
        let window = NSWindow(contentViewController: hosting)
        window.title = "AgenticBAR Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func present() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
