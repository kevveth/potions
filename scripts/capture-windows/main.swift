import CoreGraphics
import Foundation

// Prints the window number of each on-screen window the given process owns, one per
// line. The menu-bar item itself is drawn by macOS, so it isn't listed.
guard CommandLine.arguments.count == 2, let pid = Int(CommandLine.arguments[1]) else {
    FileHandle.standardError.write(Data("usage: capture-windows <pid>\n".utf8))
    exit(2)
}
let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
for window in windows where window[kCGWindowOwnerPID as String] as? Int == pid {
    if let number = window[kCGWindowNumber as String] as? Int { print(number) }
}
