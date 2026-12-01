import Foundation

/// The extension point for future agents. A Grok source can implement this
/// protocol without touching the Devin Terminal implementation or the Touch
/// Bar presentation code.
public protocol SessionSource {
    var sourceName: String { get }
    func fetchSessions() throws -> [AgentSession]
    func activate(session: AgentSession) throws
    func sendApproval(_ action: ApprovalAction, to session: AgentSession) throws
}
