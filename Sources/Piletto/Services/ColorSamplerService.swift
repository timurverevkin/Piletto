import AppKit
import Foundation

enum ColorSamplerService {
    /// Presents the system color sampler. Returns nil if the user cancels (Esc).
    @MainActor
    static func sample() async -> NSColor? {
        await withCheckedContinuation { continuation in
            let sampler = NSColorSampler()
            sampler.show { color in
                // Callback may arrive off the main actor; hop back before resuming.
                Task { @MainActor in
                    continuation.resume(returning: color)
                }
            }
        }
    }
}
