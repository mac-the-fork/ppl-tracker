import SwiftUI

/// A big weight readout that turns into a number field when tapped, so large
/// changes don't take dozens of ± taps. Commits when the keyboard's Done is
/// tapped or focus leaves; rounds to the nearest 0.5 lb or 0.25 kg.
struct TypeableWeight: View {
    @Binding var weight: Double
    var font: Font = .system(size: 48)
    /// Bodyweight exercises type the *added* weight.
    var bodyweight = false
    var minimum: Double = 0

    @State private var editing = false
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        Group {
            if editing {
                HStack(spacing: 6) {
                    if bodyweight { Text("+").font(font).foregroundStyle(.secondary) }
                    TextField("Weight", text: $text)
                        .keyboardType(.decimalPad)
                        .focused($focused)
                        .multilineTextAlignment(.center)
                        .font(font)
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .onSubmit(commit)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            } else {
                Button(action: begin) {
                    Text(Format.weight(weight, bodyweight: bodyweight))
                        .font(font)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .underline(color: .secondary.opacity(0.3))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Tap to type a weight")
            }
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused && editing { commit() }
        }
        // Apply as you type, so tapping Log set without Done still uses it.
        .onChange(of: text) { _, newValue in
            if editing, let value = Self.parse(newValue), value >= minimum { weight = value }
        }
        .toolbar {
            if editing {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = false }
                }
            }
        }
    }

    private func begin() {
        text = weight.formatted(.number.precision(.fractionLength(0...2)).grouping(.never))
        editing = true
        Task { @MainActor in focused = true }
    }

    private func commit() {
        if let value = Self.parse(text) {
            let grid = Format.unit == .lb ? 2.0 : 4.0
            weight = max(minimum, (value * grid).rounded() / grid)
        }
        editing = false
    }

    private static func parse(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: "."))
    }
}

/// Ends any text editing, committing a typed weight. Called before actions
/// like Log set.
@MainActor
func dismissKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
