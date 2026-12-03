import os

/// Central log categories for hardware-only Touch Bar interactions. These
/// messages intentionally contain no session or user content.
enum AgenticBarLog {
    static let touchBar = Logger(subsystem: "dev.agenticbar", category: "touchbar")
    static let stats = Logger(subsystem: "dev.agenticbar", category: "stats")
}
