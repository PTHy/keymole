import Foundation

public struct HandoffRequest: Sendable {
    public static let timeout: TimeInterval = 300
    public let id = UUID().uuidString
    public let guarded: Bool
    public let lifetime: TimeInterval
    private let startedAt: TimeInterval

    public init(guarded: Bool, lifetime: TimeInterval, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        self.guarded = guarded
        self.lifetime = lifetime
        startedAt = now
    }

    public func isExpired(now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
        now - startedAt >= Self.timeout
    }

    public func canSave(confirmedUnprotected: Bool, now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
        !isExpired(now: now) && (guarded || confirmedUnprotected)
    }
}
