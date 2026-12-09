import SwiftUI
import UIKit

/// "Paper and ink" (direction C): cream paper, hairline outlines instead of
/// filled cards, ink type, and rust used only for good news. Fonts are Apple's
/// New York (serif, for headings and numbers) and SF (everything else).
/// Every color has a warm dark-mode counterpart.
enum Theme {
    static let paper = dynamic(light: 0xF7F3EA, dark: 0x141210)
    /// Rows in system forms, a touch off the paper so they read as rows.
    static let raised = dynamic(light: 0xFBF8F2, dark: 0x1B1815)
    static let ink = dynamic(light: 0x191714, dark: 0xEDE6DA)
    static let onInk = dynamic(light: 0xF7F3EA, dark: 0x141210)
    static let muted = dynamic(light: 0x857C70, dark: 0x9A9083)
    /// Card outlines.
    static let rule = dynamic(light: 0xDDD4C4, dark: 0x3A342C)
    /// Dividers inside cards.
    static let hairline = dynamic(light: 0xE8E0D2, dark: 0x2C2721)
    /// Good news only: weight going up, bests, progress.
    static let rust = dynamic(light: 0xB4532F, dark: 0xE08A62)

    static func serif(_ size: CGFloat) -> Font { .system(size: size, design: .serif) }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

// MARK: - Building blocks

extension View {
    /// An outlined card on paper.
    func paperCard(padding: CGFloat = 12, emphasized: Bool = false) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(emphasized ? Theme.ink : Theme.rule, lineWidth: emphasized ? 1.5 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 16))
    }

    /// Paper background for lists and forms; pair with `.listRowBackground(Theme.raised)`.
    func paperBackground() -> some View {
        self.scrollContentBackground(.hidden).background(Theme.paper)
    }
}

/// A system Form on paper, with rows a touch lighter than the page.
struct PaperForm<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form { Group { content }.listRowBackground(Theme.raised) }
            .paperBackground()
            .tint(Theme.ink)
    }
}

/// A system List on paper, matching `PaperForm`.
struct PaperList<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        List { Group { content }.listRowBackground(Theme.raised) }
            .paperBackground()
            .tint(Theme.ink)
    }
}

/// The primary action: a filled ink capsule.
struct InkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.onInk)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.ink, in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Capsule())
    }
}

/// Secondary actions: an outlined capsule.
struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .overlay(Capsule().strokeBorder(Theme.rule))
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Capsule())
    }
}

/// The round − and + steppers.
struct StepButtonStyle: ButtonStyle {
    var size: CGFloat = 48

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3)
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(Theme.rule))
            .background(configuration.isPressed ? Theme.hairline : .clear, in: Circle())
            .contentShape(Circle())
    }
}

/// Small grey section label used above cards.
struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.caption).foregroundStyle(Theme.muted).padding(.leading, 4)
    }
}
