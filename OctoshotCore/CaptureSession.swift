import Foundation

public struct CaptureSession {
    public private(set) var id: UUID?

    public init() {}

    public var isActive: Bool { id != nil }

    public mutating func begin() -> UUID? {
        guard id == nil else { return nil }
        let sessionID = UUID()
        id = sessionID
        return sessionID
    }

    public func isCurrent(_ sessionID: UUID) -> Bool {
        id == sessionID
    }

    public mutating func end() {
        id = nil
    }
}
