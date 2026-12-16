import AppKit
import SwiftUI

private enum LocalFavIconCache {
    static let shared: NSCache<NSURL, NSImage> = {
        let cache = NSCache<NSURL, NSImage>()
        cache.countLimit = 1000
        cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()

    private static let missingLock = NSLock()
    private static var missingURLs: Set<URL> = []

    static func isKnownMissing(_ url: URL) -> Bool {
        missingLock.lock()
        defer { missingLock.unlock() }
        return missingURLs.contains(url)
    }

    static func markMissing(_ url: URL) {
        missingLock.lock()
        missingURLs.insert(url)
        missingLock.unlock()
    }
}

/// Non-publishing scroll gate shared between `ContainerView`'s `ScrollView` and `TabItem` rows
/// so scrolling over dozens/hundreds of tabs triggers zero SwiftUI hover invalidations.
final class SidebarScrollGate {
    var isScrolling = false
}

struct LocalFavIcon: View {
    let faviconLocalFile: URL?
    let textColor: Color

    @State private var image: NSImage?
    @State private var loadedURL: URL?

    var body: some View {
        Group {
            if let resolved = currentImage {
                Image(nsImage: resolved)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
                    .cornerRadius(4)
            } else {
                Image(systemName: "globe")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
                    .foregroundColor(textColor)
            }
        }
        .onAppear {
            loadFaviconIfNeeded(for: faviconLocalFile)
        }
        .onChange(of: faviconLocalFile) { _, newURL in
            loadFaviconIfNeeded(for: newURL)
        }
    }

    private var currentImage: NSImage? {
        if let localURL = faviconLocalFile {
            if let cached = LocalFavIconCache.shared.object(forKey: localURL as NSURL) {
                return cached
            }
            if loadedURL == localURL {
                return image
            }
        }
        return nil
    }

    private func loadFaviconIfNeeded(for localURL: URL?) {
        guard let localURL else {
            if loadedURL != nil || image != nil {
                loadedURL = nil
                image = nil
            }
            return
        }
        // `currentImage` already reads `LocalFavIconCache.shared` synchronously; avoid redundant @State writes.
        if LocalFavIconCache.shared.object(forKey: localURL as NSURL) != nil {
            return
        }
        if LocalFavIconCache.isKnownMissing(localURL) {
            return
        }
        if loadedURL == localURL, image != nil {
            return
        }

        // Loading may block briefly, so read off the main thread
        DispatchQueue.global(qos: .utility).async {
            guard FileManager.default.fileExists(atPath: localURL.path),
                  let loadedImage = NSImage(contentsOfFile: localURL.path)
            else {
                LocalFavIconCache.markMissing(localURL)
                return
            }
            LocalFavIconCache.shared.setObject(loadedImage, forKey: localURL as NSURL)
            DispatchQueue.main.async {
                guard self.faviconLocalFile == localURL else { return }
                self.loadedURL = localURL
                self.image = loadedImage
            }
        }
    }
}

struct FavIcon: View {
    let isWebViewReady: Bool
    let favicon: URL?
    let faviconLocalFile: URL?
    let textColor: Color
    var isPlayingMedia: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let faviconLocalFile {
                LocalFavIcon(
                    faviconLocalFile: faviconLocalFile,
                    textColor: textColor
                )
            } else if let favicon, isWebViewReady, favicon.pathExtension.isEmpty == false {
                AsyncImage(
                    url: favicon
                ) { image in
                    image
                        .resizable()
                        .scaledToFit()
                        .frame(width: 16, height: 16)
                } placeholder: {
                    LocalFavIcon(
                        faviconLocalFile: faviconLocalFile,
                        textColor: textColor
                    )
                }
            } else {
                LocalFavIcon(
                    faviconLocalFile: faviconLocalFile,
                    textColor: textColor
                )
            }

            if isPlayingMedia {
                Image(systemName: "speaker.wave.2.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 8, height: 8)
                    .foregroundColor(textColor.opacity(0.8))
            }
        }
        .frame(width: isPlayingMedia ? 28 : 16, height: 16)
    }
}

struct TabItem: View, Equatable {
    let tab: Tab
    let isSelected: Bool
    let isDragging: Bool
    var isAgentActive: Bool = false
    var scrollGate: SidebarScrollGate?
    let onTap: () -> Void
    let onRestoreActive: () -> Void
    let onPinToggle: () -> Void
    let onFavoriteToggle: () -> Void
    let onClose: () -> Void
    let onDuplicate: () -> Void
    let onMoveToContainer: (TabContainer) -> Void
    @Environment(\.colorScheme) private var colorScheme
    let availableContainers: [TabContainer]

    @Environment(\.theme) private var theme
    @State private var isHovering = false

    static func == (lhs: TabItem, rhs: TabItem) -> Bool {
        lhs.tab.id == rhs.tab.id
            && lhs.tab.title == rhs.tab.title
            && lhs.tab.faviconLocalFile == rhs.tab.faviconLocalFile
            && lhs.tab.favicon == rhs.tab.favicon
            && lhs.tab.isWebViewReady == rhs.tab.isWebViewReady
            && lhs.tab.isPlayingMedia == rhs.tab.isPlayingMedia
            && lhs.tab.type == rhs.tab.type
            && lhs.isSelected == rhs.isSelected
            && lhs.isDragging == rhs.isDragging
            && lhs.isAgentActive == rhs.isAgentActive
            && lhs.availableContainers.count == rhs.availableContainers.count
    }

    var body: some View {
        HStack {
            FavIcon(
                isWebViewReady: tab.isWebViewReady,
                favicon: tab.favicon,
                faviconLocalFile: tab.faviconLocalFile,
                textColor: textColor,
                isPlayingMedia: tab.isPlayingMedia
            )
            tabTitle
            Spacer(minLength: 4)
            if isHovering {
                actionButton
            }
        }
        .onAppear {
            if isSelected {
                onRestoreActive()
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 34)
        .opacity(isDragging ? 0.0 : 1.0)
        .background(backgroundColor, in: .rect(cornerRadius: 10))
        .overlay {
            if isDragging {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(
                        theme.invertedSolidWindowBackgroundColor.opacity(0.25),
                        style: StrokeStyle(lineWidth: 1, dash: [5, 5])
                    )
            } else if isAgentActive {
                TabAgentRainbowShimmer(tabID: tab.id, isSelected: isSelected, cornerRadius: 10)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture {
            onTap()
        }
        .onHover { hovering in
            if scrollGate?.isScrolling == true {
                if isHovering {
                    isHovering = false
                }
                return
            }
            if isHovering != hovering {
                isHovering = hovering
            }
        }
        .contextMenu { contextMenuItems }
    }

    private var tabTitle: some View {
        Text(tab.title)
            .font(.system(size: 13))
            .foregroundColor(textColor)
            .lineLimit(1)
    }

    private var backgroundColor: Color {
        if isDragging {
            return theme.activeTabBackground.opacity(0.1)
        } else if isSelected {
            return theme.activeTabBackground
        } else if isHovering {
            if colorScheme == .dark {
                return theme.activeTabBackground.opacity(0.3)
            } else {
                return theme.activeTabBackground.opacity(0.1)
            }
        }
        return .clear
    }

    private var textColor: Color {
        isSelected ? .white : theme.foreground
    }

    @ViewBuilder
    private var actionButton: some View {
        let isUnpinButton = tab.type == .pinned && !tab.isWebViewReady
        ActionButton(
            icon: isUnpinButton ? "pin.slash" : "xmark",
            color: textColor,
            action: isUnpinButton ? onPinToggle : onClose
        )
        .help(isUnpinButton ? L10n.string("Unpin Tab") : L10n.string("Close Tab"))
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        Button(action: onPinToggle) {
            Label(
                tab.type == .pinned ? L10n.string("Unpin Tab") : L10n.string("Pin Tab"),
                systemImage: tab.type == .pinned ? "pin.slash" : "pin"
            )
        }

        Button(action: onFavoriteToggle) {
            Label(
                tab.type == .fav ? L10n.string("Remove from Favorites") : L10n.string("Add to Favorites"),
                systemImage: tab.type == .fav ? "star.slash" : "star"
            )
        }

        Button(action: onDuplicate) {
            Label("Duplicate Tab", systemImage: "doc.on.doc")
        }
        .disabled(!tab.isWebViewReady)

        Divider()

        if availableContainers.count > 1 {
            Divider()

            Menu("Move to Container") {
                ForEach(availableContainers) { container in
                    if tab.container.id != container.id {
                        Button(action: { onMoveToContainer(container) }) {
                            Text(container.emoji.isEmpty ? container.name : "\(container.emoji) \(container.name)")
                        }
                    }
                }
            }

            Divider()
        }

        Button(role: .destructive, action: onClose) {
            Label("Close Tab", systemImage: "xmark")
        }
    }
}

struct ActionButton: View {
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .frame(width: 12, height: 12)
                .foregroundColor(color)
                .fontWeight(.semibold)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
