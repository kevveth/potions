import Foundation

/// An AI coding assistant whose usage is shown.
enum Tool: CaseIterable, Sendable {
    case claude, codex
}

/// A rolling usage limit a Tool enforces.
/// (SwiftUI also has a `Window` type; inside this app the name means this one.)
enum Window: CaseIterable, Sendable {
    case fiveHour, sevenDay
}

/// What one Reading says about one Window.
struct WindowReading: Equatable, Sendable {
    /// 0 (nothing used) to 100 (limit reached).
    var percentUsed: Double
    var resetsAt: Date
}

/// One observation of a Tool's Windows.
struct Reading: Equatable, Sendable {
    var tool: Tool
    var windows: [Window: WindowReading]
}
