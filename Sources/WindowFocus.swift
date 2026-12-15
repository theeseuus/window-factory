import Foundation

enum WindowFocus {
    // AXFocusedWindow can still name a background app's last window. Require
    // the real foreground window to remain focused across successive samples.
    @MainActor static func confirm(check: () throws -> Void,request: () throws -> Void,
        focused: () -> Bool,pause: () async throws -> Void = { try await Task.sleep(for:.milliseconds(40)) }) async throws {
        var stable = 0
        for attempt in 0..<25 {
            try Task.checkCancellation(); try check()
            if attempt == 0 || (stable == 0 && (attempt == 8 || attempt == 16)) { try request() }
            try await pause(); try Task.checkCancellation(); try check()
            stable = focused() ? stable+1 : 0
            if stable == 6 { return }
        }
        throw FactoryError("Stable foreground window focus was not confirmed.")
    }
}
