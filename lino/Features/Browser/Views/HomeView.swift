import SwiftUI

struct HomeView: View {
    @Environment(\.theme) var theme
    @ObservedObject var cornerRadiusBox: BrowserContentCornerRadiusBox
    @EnvironmentObject private var sidebarManager: SidebarManager

    init(cornerRadiusBox: BrowserContentCornerRadiusBox = BrowserContentCornerRadiusBox()) {
        self.cornerRadiusBox = cornerRadiusBox
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
                .ignoresSafeArea(.all)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .background(theme.background.opacity(0.85))
                .background(
                    BlurEffectView(material: .underWindowBackground, blendingMode: .behindWindow)
                )

            HStack {
                URLBarButton(
                    systemName: "sidebar.left",
                    isEnabled: true,
                    foregroundColor: theme.foreground.opacity(0.3),
                    action: { sidebarManager.toggleSidebar() }
                )
                .linoShortcut(KeyboardShortcuts.App.toggleSidebar)
            }
            .zIndex(3)
            .frame(maxWidth: .infinity, alignment: sidebarManager.sidebarPosition == .primary ? .leading : .trailing)
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .ignoresSafeArea(.all)
            .opacity(sidebarManager.isSidebarHidden ? 1 : 0)

            VStack(alignment: .center, spacing: 16) {
                Image("lino-logo-plain")
                    .resizable()
                    .renderingMode(.template)
                    .frame(width: 72, height: 72)
                    .foregroundColor(theme.foreground.opacity(0.2))

                Text("Where every click feels light.")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(theme.foreground.opacity(0.2))
            }
            .offset(x: -10, y: 120)
            .zIndex(2)

            VStack(spacing: 0) {
                Spacer()
                    .frame(height: 324)

                HomeShortcutsView()

                Spacer(minLength: 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .zIndex(1)

            LauncherView(clearOverlay: true)
                .zIndex(2)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadiusBox.radius, style: .continuous))
    }
}
