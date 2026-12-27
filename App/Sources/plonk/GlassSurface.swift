import SwiftUI

// Liquid Glass on macOS 26, and the closest material everywhere older. Every
// glass shape in the app goes through here, so the fallback is decided once.

/// How a piece of glass behaves: plain, tinted, or reacting to the pointer the
/// way a control does; and what stands in for it where there is no glass.
struct GlassStyle {
    var tint: Color?
    var interactive = false
    /// The fallback's colour. Without one it is a bare material.
    var fill: Color?
    /// The fill over real glass, where it should be thinner than `fill`.
    var glassFill: Color?
    /// Whether the fallback blurs what is under it. Only something that floats
    /// over content needs to; on the page, blur on blur is fog.
    var floats = true

    static let plain = GlassStyle()
    /// Buttons, selects, tiles that can be pressed.
    static let control = GlassStyle(interactive: true, fill: Ink.control, floats: false)
    /// A group of buttons whose segments react themselves.
    static let field = GlassStyle(fill: Ink.control, floats: false)
    /// The sidebar.
    static let panel = GlassStyle(fill: Ink.panel, floats: false)
    /// The command bar, with the page scrolling beneath it.
    static let bar = GlassStyle(interactive: true, fill: Ink.bar, glassFill: Ink.bar.opacity(0.4))
}

/// Whether glass is drawn: the system has to support it and the user has to
/// want it. Views read it from the environment (`\.glassOn`), which a window
/// that observes the model sets from config, so flipping the setting redraws
/// them like any other change. `userEnabled` is only the default for a panel
/// built without the model, and is set from config before any window exists.
enum GlassSupport {
    static let systemSupports: Bool = {
        #if compiler(>=6.2)
            if #available(macOS 26, *) { return true }
        #endif
        return false
    }()

    static var userEnabled = true

    static var isNative: Bool { systemSupports && userEnabled }
}

private struct GlassOnKey: EnvironmentKey {
    static var defaultValue: Bool { GlassSupport.isNative }
}

extension EnvironmentValues {
    var glassOn: Bool {
        get { self[GlassOnKey.self] }
        set { self[GlassOnKey.self] = newValue }
    }
}

struct GlassSurface<S: InsettableShape>: ViewModifier {
    var shape: S
    var style: GlassStyle = .plain
    /// Off for a window's own ground, which has the window's edge.
    var edged = true
    @Environment(\.glassOn) private var glassOn

    @ViewBuilder func body(content: Content) -> some View {
        #if compiler(>=6.2)
            if glassOn, #available(macOS 26, *) {
                // Over a plain page glass has nothing to bend and all but
                // disappears, so it carries the fill and the edge as well.
                content
                    .background { if let fill = style.glassFill ?? style.fill { shape.fill(fill) } }
                    .glassEffect(glass, in: shape)
                    .overlay {
                        if edged {
                            shape.strokeBorder(Ink.edge).allowsHitTesting(false)
                            shape.strokeBorder(rim).allowsHitTesting(false)
                        }
                    }
            } else {
                materialSurface(content)
            }
        #else
            materialSurface(content)
        #endif
    }

    /// Light caught by the top edge, gone by the middle.
    private var rim: LinearGradient {
        LinearGradient(colors: [Ink.rim, .clear], startPoint: .top, endPoint: .center)
    }

    #if compiler(>=6.2)
        @available(macOS 26, *)
        private var glass: Glass26 {
            var glass = Glass26.regular
            if let tint = style.tint { glass = glass.tint(tint) }
            return glass.interactive(style.interactive)
        }
    #endif

    private func materialSurface(_ content: Content) -> some View {
        content
            .background {
                if style.floats { shape.fill(style.fill == nil ? .regularMaterial : .ultraThinMaterial) }
                if let fill = style.tint ?? style.fill { shape.fill(fill) }
            }
            .overlay(shape.strokeBorder(Ink.edge).allowsHitTesting(false))
    }
}

#if compiler(>=6.2)
    @available(macOS 26, *)
    typealias Glass26 = SwiftUI.Glass
#endif

extension View {
    func glassSurface(radius: CGFloat, style: GlassStyle = .plain) -> some View {
        modifier(
            GlassSurface(
                shape: RoundedRectangle(cornerRadius: radius, style: .continuous),
                style: style))
    }

    func glassCapsule(_ style: GlassStyle = .plain) -> some View {
        modifier(GlassSurface(shape: Capsule(style: .circular), style: style))
    }
}

extension View {
    /// Sets `\.glassOn` from the user's setting. Every window that observes the
    /// model applies it at its root, so flipping the switch redraws in place.
    func glass(from model: AppModel) -> some View {
        environment(\.glassOn, GlassSupport.systemSupports && model.config.appearance.liquidGlass)
    }
}
