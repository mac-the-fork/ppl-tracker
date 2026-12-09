import SwiftUI
import PPLCore

/// Shown once on a fresh install (DESIGN 4.12): what the app is, credit for
/// the program, and lb or kg, so starting weights are entered in the right
/// unit. Start leads into the starting-weights screen.
struct WelcomeView: View {
    let onStart: (WeightUnit) -> Void
    @State private var unit: WeightUnit = Locale.current.measurementSystem == .us ? .lb : .kg

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("PPL").font(Theme.serif(40))
            Text("A beginner push, pull, legs program. Six workouts in a row, and the weight goes up when you earn it.")
                .font(.body)
                .foregroundStyle(Theme.ink)
                .padding(.top, 14)
            Text("Based on the PPL program by u/Metallicadpa.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .padding(.top, 10)

            VStack(alignment: .leading, spacing: 8) {
                Text("You lift in").font(.subheadline).foregroundStyle(Theme.muted)
                Picker("Units", selection: $unit) {
                    Text("lb").tag(WeightUnit.lb)
                    Text("kg").tag(WeightUnit.kg)
                }
                .pickerStyle(.segmented)
                Text("You can change this later in Settings.").font(.caption).foregroundStyle(Theme.muted)
            }
            .padding(.top, 40)

            Spacer(minLength: 24)

            Button("Start") { onStart(unit) }
                .buttonStyle(InkButtonStyle())
            Text("Next: your goal and starting weights")
                .font(.caption)
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 24)
        .padding(.top, 48)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.paper.ignoresSafeArea())
    }
}
