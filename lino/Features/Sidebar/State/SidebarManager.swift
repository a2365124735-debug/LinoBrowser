import SwiftUI

enum SidebarPosition: String, Hashable {
    case primary
    case secondary
}

@MainActor
class SidebarManager: ObservableObject {
    static let minSidebarWidth: CGFloat = 260
    static let maxSidebarWidth: CGFloat = 480
    private static let sidebarWidthKey = "ui.sidebar.width"

    @AppStorage("ui.sidebar.hidden") var isSidebarHidden: Bool = false {
        didSet { objectWillChange.send() }
    }
    @AppStorage("ui.sidebar.position") var sidebarPosition: SidebarPosition = .primary {
        didSet { objectWillChange.send() }
    }
    /// Stored outside `@AppStorage`/`@Published` so live split-view dragging never hits `UserDefaults`
    /// or broadcasts `objectWillChange` across SwiftUI views on every pixel.
    var sidebarWidth: Double {
        didSet {
            guard abs(sidebarWidth - oldValue) > 0.01 else { return }
            scheduleSidebarWidthPersist()
        }
    }

    private var persistWidthWorkItem: DispatchWorkItem?

    init() {
        if let stored = UserDefaults.standard.object(forKey: Self.sidebarWidthKey) as? Double, stored > 0 {
            self.sidebarWidth = stored
        } else {
            self.sidebarWidth = 260
        }
    }

    deinit {
        persistWidthWorkItem?.cancel()
    }

    func setSidebarWidth(_ width: Double, persistImmediately: Bool = false) {
        sidebarWidth = width
        if persistImmediately {
            persistWidthWorkItem?.cancel()
            persistWidthWorkItem = nil
            UserDefaults.standard.set(width, forKey: Self.sidebarWidthKey)
        }
    }

    private func scheduleSidebarWidthPersist() {
        persistWidthWorkItem?.cancel()
        let width = sidebarWidth
        let item = DispatchWorkItem {
            UserDefaults.standard.set(width, forKey: Self.sidebarWidthKey)
        }
        persistWidthWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: item)
    }

    func clampedSidebarWidth(for windowWidth: CGFloat) -> CGFloat {
        let maxAllowed = max(
            Self.minSidebarWidth,
            min(Self.maxSidebarWidth, windowWidth * 0.35)
        )
        return min(max(Self.minSidebarWidth, CGFloat(sidebarWidth)), maxAllowed)
    }

    func toggleSidebar() {
        isSidebarHidden.toggle()
    }

    func toggleSidebarPosition() {
        sidebarPosition = sidebarPosition == .primary ? .secondary : .primary
    }
}
