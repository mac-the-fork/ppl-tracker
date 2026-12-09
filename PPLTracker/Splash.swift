import SwiftUI
import PPLCore

/// A quote shown on the launch splash.
struct Quote: Hashable {
    let text: String
    let author: String
}

/// One quote per workout in the rotation, shown on the splash for the next
/// workout. No person appears twice. Properly attributed quotes only;
/// sources are noted in DESIGN 4.8.
enum Quotes {
    static func `for`(_ workout: WorkoutID) -> Quote {
        switch workout {
        case .pullA:
            Quote(text: "Errybody wanna be a bodybuilder, but nobody wanna lift this heavy-ass weight.",
                  author: "Ronnie Coleman")
        case .pushA:
            Quote(text: "The last three or four reps is what makes the muscle grow.",
                  author: "Arnold Schwarzenegger")
        case .legsA:
            Quote(text: "The more weight you can squat to the correct depth, the stronger you are.",
                  author: "Mark Rippetoe")
        case .pullB:
            Quote(text: "The Iron never lies to you.",
                  author: "Henry Rollins")
        case .pushB:
            Quote(text: "Give me a place to stand, and I will move the earth.",
                  author: "Archimedes")
        case .legsB:
            Quote(text: "Suffer now and live the rest of your life as a champion.",
                  author: "Muhammad Ali")
        }
    }
}

/// The launch splash (style C, "framed card"): the quote in an ink-outlined
/// card. Fades out after a moment or on tap.
struct SplashView: View {
    let quote: Quote
    let onFinish: () -> Void

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            VStack(spacing: 14) {
                Text("“\(quote.text)”")
                    .font(Theme.serif(24))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.ink)
                Text(quote.author).font(.subheadline).foregroundStyle(Theme.ink)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 26)
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.ink, lineWidth: 1.5))
            .padding(.horizontal, 24)

            VStack {
                Spacer()
                Text("TAP TO START")
                    .font(.caption)
                    .kerning(1)
                    .foregroundStyle(Theme.muted)
                    .padding(.bottom, 24)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onFinish)
        .task {
            try? await Task.sleep(for: .seconds(3))
            onFinish()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
