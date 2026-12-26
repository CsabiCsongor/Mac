import SwiftUI
import AppKit

/// Property-wrapper alias for `SwiftUI.State` so the package builds cleanly with both Xcode and macOS Command Line Tools.
typealias ViewState<Value> = SwiftUI.State<Value>

/// Native macOS 26+ Liquid Glass surface with a polished translucent fallback on macOS 15.
struct LiquidGlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let interactive: Bool
    let tint: Color?

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            if let tint {
                content
                    .glassEffect(
                        interactive ? .regular.tint(tint).interactive() : .regular.tint(tint),
                        in: shape
                    )
            } else {
                content
                    .glassEffect(
                        interactive ? .regular.interactive() : .regular,
                        in: shape
                    )
            }
        } else {
            content
                .background {
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay {
                            if let tint {
                                shape.fill(tint.opacity(0.16))
                            }
                        }
                        .overlay {
                            shape.strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.45),
                                        Color.white.opacity(0.10),
                                        Color.black.opacity(0.12)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.75
                            )
                        }
                }
                .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
        }
    }
}

extension View {
    func liquidGlass<S: InsettableShape>(
        in shape: S = Capsule(),
        interactive: Bool = false,
        tint: Color? = nil
    ) -> some View {
        modifier(LiquidGlassSurface(shape: shape, interactive: interactive, tint: tint))
    }

    @ViewBuilder
    func liquidGlassGroup<Content: View>(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) -> some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

/// Full-bleed native macOS translucent window backdrop so the desktop wallpaper softly refracts behind the glass chrome.
struct WindowVibrancyBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .underWindowBackground

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
    }
}

/// Transparent window chrome configurator for edge-to-edge Liquid Glass presentation.
struct WindowChromeConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = false
            window.backgroundColor = .clear
            window.isOpaque = false
            window.toolbarStyle = .unifiedCompact
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct GlassIconButton: View {
    let systemName: String
    let helpText: String
    var disabled: Bool = false
    var active: Bool = false
    var tint: Color = .accentColor
    let action: () -> Void

    @ViewState private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(
                    disabled ? AnyShapeStyle(.tertiary) :
                    active ? AnyShapeStyle(tint) : AnyShapeStyle(.primary)
                )
                .frame(width: 28, height: 26)
                .background {
                    if active {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(tint.opacity(0.16))
                    } else if isHovered && !disabled {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.08))
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .help(helpText)
        .onHover { isHovered = $0 }
    }
}

/// Tactile glass keycap token (e.g. "AltGr", "Ctrl", "V", "@", "⌘").
struct KeycapTokenView: View {
    let label: String
    var accent: Color? = nil
    var prominent: Bool = false

    var body: some View {
        Text(label)
            .font(.system(size: prominent ? 13 : 12, weight: .semibold, design: .rounded))
            .foregroundStyle(accent ?? .primary)
            .padding(.horizontal, label.count <= 2 ? 8 : 9)
            .padding(.vertical, 4)
            .frame(minWidth: 26)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        accent != nil
                            ? accent!.opacity(prominent ? 0.18 : 0.12)
                            : Color.primary.opacity(0.07)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(
                                (accent ?? Color.primary).opacity(prominent ? 0.35 : 0.16),
                                lineWidth: 0.75
                            )
                    }
            }
            .shadow(color: .black.opacity(0.05), radius: 1, y: 1)
    }
}

/// Renders a sequence of keycaps joined by subtle '+' separators.
struct KeycapComboView: View {
    let tokens: [String]
    var accent: Color? = nil

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { idx, token in
                if idx > 0 {
                    Text("+")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                KeycapTokenView(label: token, accent: accent)
            }
        }
    }
}

extension RuleCategory {
    var accentColor: Color {
        switch self {
        case .character: return .blue
        case .keySwap: return .purple
        case .shortcut: return .orange
        case .block: return .red
        }
    }
}
