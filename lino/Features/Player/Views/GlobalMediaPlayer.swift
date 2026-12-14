import SwiftUI

struct GlobalMediaPlayer: View {
    @Environment(\.theme) var theme
    @EnvironmentObject var media: MediaController
    @EnvironmentObject var tabManager: TabManager
    @ObservedObject var layoutState: MediaPiPLayoutState

    var containerSize: CGSize = .zero

    init(layoutState: MediaPiPLayoutState, containerSize: CGSize = .zero) {
        self.layoutState = layoutState
        self.containerSize = containerSize
    }

    @State private var isHovered: Bool = false
    @State private var dragStartOrigin: CGPoint?
    @State private var resizeStartWidth: CGFloat?
    @State private var resizeStartOrigin: CGPoint?
    @State private var resizeStartChromeHeight: CGFloat = 68

    /// Show up to 4 sessions when hovered (and docked), otherwise only the most recent one.
    /// Exclude the currently active tab's media session.
    private var sessionsToShow: [MediaController.Session] {
        let activeId = tabManager.activeTab?.id
        let visible = media.visibleSessions.filter { session in
            guard let activeId else { return true }
            return session.tabID != activeId
        }
        if isHovered, !layoutState.isFloating { return Array(visible.prefix(4)) }
        return Array(visible.prefix(1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Show older session first so the most recent appears at the bottom
            ForEach(Array(sessionsToShow.reversed()), id: \.id) { session in
                MediaPlayerCard(
                    session: session,
                    layoutState: layoutState,
                    isPrimary: session.tabID == sessionsToShow.first?.tabID,
                    onDragChanged: { translation in
                        handleDragChanged(translation: translation)
                    },
                    onDragEnded: {
                        dragStartOrigin = nil
                        layoutState.isInteracting = false
                    },
                    onResizeChanged: { translation in
                        handleResizeChanged(translation: translation)
                    },
                    onResizeEnded: {
                        resizeStartWidth = nil
                        layoutState.isInteracting = false
                    },
                    onTopRightResizeChanged: { translation in
                        handleTopRightResizeChanged(translation: translation)
                    },
                    onTopRightResizeEnded: {
                        resizeStartWidth = nil
                        resizeStartOrigin = nil
                        layoutState.isInteracting = false
                    }
                )
                .environmentObject(media)
                .environmentObject(tabManager)
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear {
                        layoutState.measuredCardHeight = geo.size.height
                        if !layoutState.isFloating {
                            layoutState.measuredDockedHeight = geo.size.height
                        }
                    }
                    .onChange(of: geo.size.height) { _, newHeight in
                        layoutState.measuredCardHeight = newHeight
                        if !layoutState.isFloating {
                            layoutState.measuredDockedHeight = newHeight
                        }
                    }
            }
        )
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovered)
    }

    private func handleDragChanged(translation: CGSize) {
        guard containerSize.width > 32, containerSize.height > 32 else { return }
        if dragStartOrigin == nil {
            layoutState.isInteracting = true
            if !layoutState.isFloating {
                let startOrigin = usableDockedOrigin()
                layoutState.floatingWidth = max(240, layoutState.dockedFrameInWindow.width)
                layoutState.floatingOrigin = startOrigin
                layoutState.isFloating = true
            }
            dragStartOrigin = layoutState.floatingOrigin ?? usableDockedOrigin()
        }
        guard let start = dragStartOrigin else { return }
        let cardWidth = layoutState.isFloating ? layoutState.floatingWidth : max(240, layoutState.dockedFrameInWindow.width)
        let cardHeight = max(68, layoutState.measuredCardHeight)
        let maxX = max(8, containerSize.width - cardWidth - 8)
        let maxY = containerSize.height - cardHeight - 8
        let newX = min(max(8, start.x + translation.width), maxX)
        let newY = maxY >= 8
            ? min(max(8, start.y + translation.height), maxY)
            : max(8, maxY)
        layoutState.floatingOrigin = CGPoint(x: newX, y: newY)
    }

    private func usableDockedOrigin() -> CGPoint {
        let docked = layoutState.dockedFrameInWindow
        if docked.width > 10, docked.maxY > 24 {
            return docked.origin
        }
        let cardWidth = max(240, layoutState.floatingWidth)
        let cardHeight = max(68, layoutState.measuredCardHeight)
        return CGPoint(
            x: max(8, containerSize.width - cardWidth - 16),
            y: max(8, containerSize.height - cardHeight - 16)
        )
    }

    private func handleResizeChanged(translation: CGSize) {
        guard containerSize.width > 32, containerSize.height > 32 else { return }
        if resizeStartWidth == nil {
            layoutState.isInteracting = true
            if !layoutState.isFloating {
                layoutState.floatingWidth = max(240, layoutState.dockedFrameInWindow.width)
                layoutState.floatingOrigin = usableDockedOrigin()
                layoutState.isFloating = true
            }
            let startW = layoutState.floatingWidth
            let aspect = currentVideoAspectRatio
            resizeStartWidth = startW
            resizeStartOrigin = layoutState.floatingOrigin ?? usableDockedOrigin()
            resizeStartChromeHeight = max(48, layoutState.measuredCardHeight - (media.primary?.hasVideo == true ? startW / aspect : 0))
        }
        guard let startWidth = resizeStartWidth,
              let startOrigin = resizeStartOrigin
        else {
            return
        }
        let aspect = currentVideoAspectRatio
        let hasVideo = media.primary?.hasVideo == true
        let maxWidthByX = containerSize.width - startOrigin.x - 8
        let maxHeight = max(resizeStartChromeHeight, containerSize.height - startOrigin.y - 8)
        let maxWidthByY = hasVideo ? (maxHeight - resizeStartChromeHeight) * aspect : 720
        let maxAllowedWidth = max(240, min(720, maxWidthByX, maxWidthByY))
        layoutState.floatingWidth = min(max(240, startWidth + translation.width), maxAllowedWidth)
    }

    private func handleTopRightResizeChanged(translation: CGSize) {
        guard containerSize.width > 32, containerSize.height > 32 else { return }
        if resizeStartWidth == nil {
            layoutState.isInteracting = true
            if !layoutState.isFloating {
                layoutState.floatingWidth = max(240, layoutState.dockedFrameInWindow.width)
                layoutState.floatingOrigin = usableDockedOrigin()
                layoutState.isFloating = true
            }
            let startW = layoutState.floatingWidth
            let aspect = currentVideoAspectRatio
            resizeStartWidth = startW
            resizeStartOrigin = layoutState.floatingOrigin ?? usableDockedOrigin()
            resizeStartChromeHeight = max(48, layoutState.measuredCardHeight - (media.primary?.hasVideo == true ? startW / aspect : 0))
        }
        guard let startWidth = resizeStartWidth,
              let startOrigin = resizeStartOrigin
        else {
            return
        }
        let aspect = currentVideoAspectRatio
        let hasVideo = media.primary?.hasVideo == true
        let startHeight = resizeStartChromeHeight + (hasVideo ? startWidth / aspect : 0)
        let startBottomY = startOrigin.y + startHeight

        let maxWidthByX = containerSize.width - startOrigin.x - 8
        let maxHeight = max(resizeStartChromeHeight, startBottomY - 8)
        let maxWidthByY = hasVideo ? (maxHeight - resizeStartChromeHeight) * aspect : 720
        let maxAllowedWidth = max(240, min(720, maxWidthByX, maxWidthByY))

        let clampedWidth = min(max(240, startWidth + translation.width), maxAllowedWidth)
        let exactHeight = resizeStartChromeHeight + (hasVideo ? clampedWidth / aspect : 0)

        layoutState.floatingWidth = clampedWidth
        layoutState.floatingOrigin = CGPoint(
            x: startOrigin.x,
            y: max(8, startBottomY - exactHeight)
        )
    }

    private var currentVideoAspectRatio: CGFloat {
        min(max(media.primary?.videoAspectRatio ?? (16.0 / 9.0), 1.0), 2.4)
    }

    private func clampOriginToBounds(forWidth width: CGFloat) {
        guard let currentOrigin = layoutState.floatingOrigin else { return }
        let cardHeight = max(68, layoutState.measuredCardHeight)
        let maxX = max(8, containerSize.width - width - 8)
        let maxY = max(8, containerSize.height - cardHeight - 8)
        layoutState.floatingOrigin = CGPoint(
            x: min(max(8, currentOrigin.x), maxX),
            y: min(max(8, currentOrigin.y), maxY)
        )
    }
}

private struct MediaPlayerCard: View {
    @Environment(\.theme) var theme
    @EnvironmentObject var media: MediaController
    @EnvironmentObject var tabManager: TabManager

    let session: MediaController.Session
    @ObservedObject var layoutState: MediaPiPLayoutState
    let isPrimary: Bool
    var onDragChanged: (CGSize) -> Void = { _ in }
    var onDragEnded: () -> Void = {}
    var onResizeChanged: (CGSize) -> Void = { _ in }
    var onResizeEnded: () -> Void = {}
    var onTopRightResizeChanged: (CGSize) -> Void = { _ in }
    var onTopRightResizeEnded: () -> Void = {}

    @State private var showVolume: Bool = false
    @State private var showVideo: Bool = SettingsStore.shared.autoPiPEnabled
    @State private var hovered: Bool = false

    private var shouldShowVideoPreview: Bool {
        session.hasVideo && showVideo && isPrimary
    }

    @ViewBuilder
    private var faviconView: some View {
        if let url = session.favicon {
            AsyncImage(url: url) { image in
                image.resizable()
            } placeholder: {
                Image(systemName: "play.rectangle.fill")
                    .resizable()
            }
        } else {
            Image(systemName: "play.rectangle.fill")
                .resizable()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if shouldShowVideoPreview {
                videoPreview
            }

            HStack(spacing: 6) {
                if hovered || shouldShowVideoPreview, !session.title.isEmpty {
                    Text(session.title)
                        .lineLimit(1)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Spacer(minLength: 0)
                }
                if layoutState.isFloating, isPrimary {
                    Button {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                            media.resetFloatingLayout()
                        }
                    } label: {
                        Image(systemName: "dock.rectangle")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(PlayerIconButtonStyle(isEnabled: true))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .help("Restore to sidebar")
                }
                Button {
                    media.closeSession(session.tabID)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(PlayerIconButtonStyle(isEnabled: true))
                .foregroundStyle(Color.white.opacity(0.9))
                .help("Hide media player")
            }
            .padding(.horizontal, 8)
            .padding(.top, shouldShowVideoPreview ? 2 : 6)

            HStack {
                Button { tabManager.activateTab(id: session.tabID) } label: {
                    faviconView
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                .buttonStyle(PlayerIconButtonStyle(isEnabled: true))
                .help("Go to playing tab")

                Spacer()

                Button(action: { media.previousTrack(session.tabID) }) {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .opacity(session.canGoPrevious ? 1.0 : 0.35)
                }
                .buttonStyle(PlayerIconButtonStyle(isEnabled: session.canGoPrevious))
                .disabled(!session.canGoPrevious)

                Button(action: { media.togglePlayPause(session.tabID) }) {
                    Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 14, weight: .bold))
                }
                .buttonStyle(PlayerIconButtonStyle(isEnabled: true))

                Button(action: { media.nextTrack(session.tabID) }) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .opacity(session.canGoNext ? 1.0 : 0.35)
                }
                .buttonStyle(PlayerIconButtonStyle(isEnabled: session.canGoNext))
                .disabled(!session.canGoNext)

                Spacer()

                if session.hasVideo, isPrimary {
                    Button {
                        tabManager.activateTab(id: session.tabID)
                    } label: {
                        Image(systemName: "pip.fill")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(PlayerIconButtonStyle(isEnabled: true))
                    .help("Back to video tab")
                }

                Button {
                    withAnimation(.easeOut(duration: 0.15)) { showVolume.toggle() }
                } label: {
                    Image(systemName: session.volume <= 0.001 ? "speaker.slash.fill" : "speaker.wave.2.fill"
                    )
                    .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(PlayerIconButtonStyle(isEnabled: true))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            if showVolume {
                Slider(value: Binding(
                    get: { session.volume },
                    set: { media.setVolume(for: session.tabID, $0) }
                ), in: 0 ... 1)
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
            }
        }
        .background(
            ZStack {
                InteractiveHitRegion()
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.black.opacity(0.85))
                    .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 3)
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.05), lineWidth: 1)
        )
        .overlay(alignment: .bottomTrailing) {
            if isPrimary {
                Color.clear
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 2, coordinateSpace: .named("linoBrowserRoot"))
                            .onChanged { value in
                                onResizeChanged(value.translation)
                            }
                            .onEnded { _ in
                                onResizeEnded()
                            }
                    )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(Rectangle())
        // simultaneousGesture keeps close/play buttons tappable; a parent DragGesture
        // was eating clicks so the PiP X appeared broken.
        .simultaneousGesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .named("linoBrowserRoot"))
                .onChanged { value in
                    onDragChanged(value.translation)
                }
                .onEnded { _ in
                    onDragEnded()
                }
        )
        .onHover { hovered = $0 }
        .onAppear {
            showVideo = SettingsStore.shared.autoPiPEnabled
            syncCaptureState()
        }
        .onDisappear { media.stopVideoCapture(for: session.tabID) }
        .onReceive(SettingsStore.shared.$autoPiPEnabled.removeDuplicates()) { newValue in
            showVideo = newValue
            if !newValue {
                media.stopVideoCapture(for: session.tabID)
            }
        }
        .onChange(of: showVideo) { _, newValue in
            if !newValue {
                media.stopVideoCapture(for: session.tabID)
            } else {
                syncCaptureState()
            }
        }
        .onChange(of: shouldShowVideoPreview) { _, _ in syncCaptureState() }
        .onChange(of: session.tabID) { oldID, _ in
            media.stopVideoCapture(for: oldID)
            syncCaptureState()
        }
        .frame(maxWidth: .infinity)
    }

    private var videoPreview: some View {
        let clampedAspect = min(max(session.videoAspectRatio, 1.0), 2.4)
        return ZStack(alignment: .topTrailing) {
            Color.black
            MediaVideoFrameCanvas(frameStore: media.videoFrameStore, tabID: session.tabID)

            if hovered || layoutState.isInteracting {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .scaleEffect(x: -1, y: 1)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.95))
                    .padding(6)
                    .background(Circle().fill(.black.opacity(0.6)))
                    .contentShape(Circle())
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 2, coordinateSpace: .named("linoBrowserRoot"))
                            .onChanged { value in
                                onTopRightResizeChanged(value.translation)
                            }
                            .onEnded { _ in
                                onTopRightResizeEnded()
                            }
                    )
                    .padding(6)
                    .help("Drag to resize")
            }
        }
        .aspectRatio(clampedAspect, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture {
            tabManager.activateTab(id: session.tabID)
        }
        .onDisappear {
            media.stopVideoCapture(for: session.tabID)
        }
    }

    private func syncCaptureState() {
        if shouldShowVideoPreview {
            media.startVideoCapture(for: session.tabID)
        } else {
            media.stopVideoCapture(for: session.tabID)
        }
    }
}

private struct MediaVideoFrameCanvas: View {
    @ObservedObject var frameStore: MediaVideoFrameStore
    let tabID: UUID

    var body: some View {
        if let frame = frameStore.frames[tabID] {
            Image(nsImage: frame)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Image(systemName: "play.rectangle.fill")
                .font(.system(size: 22))
                .foregroundStyle(Color.white.opacity(0.35))
        }
    }
}
