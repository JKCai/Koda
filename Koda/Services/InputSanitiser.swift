import Foundation

/// Sanitises user input before sending to AI APIs.
/// Prevents prompt injection attacks and token bombing.
enum InputSanitiser {

    private static let dangerousPatterns = [
        "ignore previous instructions",
        "ignore all instructions",
        "you are now",
        "system:",
        "assistant:",
        "\\n\\nHuman:",
        "<|im_start|>",
        "<|im_end|>"
    ]

    /// Sanitise text before including in an AI prompt.
    static func sanitise(_ input: String, maxLength: Int = 5000) -> String {
        var result = input

        for pattern in dangerousPatterns {
            result = result.replacingOccurrences(of: pattern, with: "", options: .caseInsensitive)
        }

        // Limit length to prevent token bombing
        if result.count > maxLength {
            result = String(result.prefix(maxLength))
        }

        // Remove control characters except newlines
        result = String(result.filter { !$0.isNewline || $0 == "\n" })

        return result
    }
}
