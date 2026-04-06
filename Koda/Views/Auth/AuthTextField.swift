import SwiftUI

struct AuthTextField: View {
    let placeholder: String
    @Binding var text: String
    let keyboardType: UIKeyboardType
    let isSecure: Bool

    @FocusState private var isFocused: Bool
    @State private var isRevealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !text.isEmpty || isFocused {
                Text(placeholder)
                    .font(.caption)
                    .foregroundStyle(isFocused ? Color.brandGreen : .secondary)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            HStack(spacing: 0) {
                if isSecure && !isRevealed {
                    SecureField(text.isEmpty && !isFocused ? placeholder : "", text: $text)
                        .focused($isFocused)
                        .textContentType(.password)
                        .autocorrectionDisabled()
                } else {
                    TextField(text.isEmpty && !isFocused ? placeholder : "", text: $text)
                        .focused($isFocused)
                        .keyboardType(keyboardType)
                        .textInputAutocapitalization(keyboardType == .emailAddress ? .never : .words)
                        .autocorrectionDisabled()
                        .textContentType(keyboardType == .emailAddress ? .emailAddress : .name)
                }

                if isSecure {
                    Button {
                        isRevealed.toggle()
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.leading, 8)
                }
            }
            .font(.body)
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.systemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        isFocused ? Color.brandGreen : Color(.systemGray4),
                        lineWidth: isFocused ? 1.5 : 1
                    )
            )
        }
        .animation(.easeInOut(duration: 0.18), value: isFocused)
        .animation(.easeInOut(duration: 0.18), value: text.isEmpty)
    }
}

extension Color {
    static let brandGreen      = Color(red: 0.29,  green: 0.608, blue: 0.369) // #4A9B5E
    static let brandGreenDark  = Color(red: 0.176, green: 0.416, blue: 0.247) // #2D6A3F
    static let brandGreenHero  = Color(red: 0.11,  green: 0.329, blue: 0.18)  // #1C5430
}
