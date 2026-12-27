import AppKit
import SwiftUI

// The app's main window: a sidebar set into the ground as its own panel, and
// the page beside it.
//
// Deliberately not a NavigationSplitView: its collapse button hides the sidebar
// outright and floats over the content pane. And no collapse button of our own
// either, because a bare toggle sitting in the corner of a sidebar is not a
// control macOS has. The sidebar drops to an icon rail on its own when the
// window gets narrow, and never goes away.
//
// The page scrolls beneath the command bar, so the bar is one piece over every
// page and is not rebuilt with them.

struct MainWindowView: View {
    @ObservedObject var model: AppModel

    static let wide: CGFloat = 200
    /// Wide enough for the traffic lights, which sit inside the panel.
    static let rail: CGFloat = 76
    /// Under this window width the sidebar is the icon rail. The presenter
    /// reads it too, to centre the traffic lights in whichever panel is drawn.
    static let railBelow: CGFloat = 780

    var body: some View {
        GeometryReader { geo in
            let rail = geo.size.width < Self.railBelow
            HStack(spacing: 0) {
                MainSidebar(model: model, rail: rail)
                    .frame(width: rail ? Self.rail : Self.wide)
                    .glassSurface(radius: Ink.panelRadius, style: .panel)
                    .railLabels()
                    .padding([.vertical, .leading], Ink.inset)
                    // The rail's labels reach out over the page.
                    .zIndex(1)
                page
            }
            .environment(\.narrowWindow, rail)
            .background(ground)
        }
        // The window hides its title bar so the sidebar reaches the top edge,
        // but the hosting view still insets the content by its height. Without
        // this everything hangs below an empty strip the width of the window.
        .ignoresSafeArea(.container, edges: .top)
        .frame(minWidth: 620, minHeight: 520)
        .foregroundStyle(Ink.text)
        .tint(Ink.accent)
        .glass(from: model)
        .accentColor(Ink.accent)
        .onAppear { if model.selectedPage == nil { model.selectedPage = model.settingsPages.first?.id } }
    }

    private var page: some View {
        Group {
            if let current = model.currentPage { current.make(model).environment(\.pageTabs, model.currentTabs) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CommandBar { model.actions?.openCommandPalette() }
        }
    }

    /// The desktop, blurred, under a wash of the window's own colour. With
    /// glass switched off the wash is solid enough to read as a plain window.
    private var ground: some View {
        let glass = GlassSupport.systemSupports && model.config.appearance.liquidGlass
        return ZStack {
            if glass {
                // Glass and not a system material: those turn whatever is
                // behind the window into one even grey.
                Color.clear.modifier(GlassSurface(shape: Rectangle(), edged: false))
                Ink.ground
            } else {
                VisualEffect(material: .underWindowBackground, state: .followsWindowActiveState)
                Ink.page.opacity(0.92)
            }
        }
        .ignoresSafeArea()
    }
}

/// The two panes of System Settings the app can send someone to. Both pages
/// are the ones a missing permission is granted on, and nothing else opens them.
enum PrivacySettings {
    static func openAccessibility() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    static func openScreenRecording() {
        // Plonk is only on that list once it has asked. The request may wait
        // for the user to answer.
        if !CGPreflightScreenCaptureAccess() {
            DispatchQueue.global(qos: .userInitiated).async { _ = CGRequestScreenCaptureAccess() }
        }
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
    }

    private static func open(_ string: String) {
        guard let url = URL(string: string) else { return }
        NSWorkspace.shared.open(url)
    }
}
