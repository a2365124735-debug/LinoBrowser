import SwiftUI

/// Guides the user on how to switch Spaces and create new Spaces via the sidebar's bottom bar.
/// Intentionally avoids checkmark/radio selection cards so it never looks like pre-selecting presets.
struct SpacesDemoStepView: View {
    @ObservedObject var viewModel: OnboardingViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.theme) private var theme

    private var colors: OnboardingColors { OnboardingColors(colorScheme: colorScheme) }

    var body: some View {
        VStack(spacing: 15) {
            VStack(spacing: 5) {
                Text("Switch and create Spaces")
                    .font(.system(size: 24, weight: .semibold))
                    .tracking(-0.4)
                    .foregroundStyle(colors.textPrimary)

                Text("Switch Spaces from the bottom bar of the sidebar, or click + anytime to create a new isolated Space.")
                    .font(.system(size: 13))
                    .foregroundStyle(colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 660)
            }

            HStack(spacing: 10) {
                guideActionPill(
                    stepNumber: "1",
                    icon: "arrow.left.arrow.right",
                    title: L10n.string("Switch Space at bottom bar"),
                    subtitle: L10n.string("Click icons to jump between workspaces"),
                    isActive: viewModel.spacesGuideFocus == .switcher
                ) {
                    viewModel.spacesGuideFocus = .switcher
                    viewModel.spacesGuideTrigger += 1
                }

                guideActionPill(
                    stepNumber: "2",
                    icon: "plus.circle",
                    title: L10n.string("Click + to create a Space"),
                    subtitle: L10n.string("Isolated tabs, cookies, proxy & profile"),
                    isActive: viewModel.spacesGuideFocus == .createNew
                ) {
                    viewModel.spacesGuideFocus = .createNew
                    viewModel.spacesGuideTrigger += 1
                }
            }
            .frame(maxWidth: 680)

            Text("Try clicking the bottom icons or + directly in the sidebar below")
                .font(.system(size: 11.5))
                .foregroundStyle(colors.textMuted)
        }
    }

    private func guideActionPill(
        stepNumber: String,
        icon: String,
        title: String,
        subtitle: String,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            performHapticFeedback(pattern: .alignment)
            action()
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isActive ? theme.accent : colors.recessed)
                        .frame(width: 24, height: 24)
                    Text(stepNumber)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(isActive ? .white : colors.textSecondary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: icon)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isActive ? theme.accent : colors.textSecondary)
                        Text(title)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(colors.textPrimary)
                            .lineLimit(1)
                    }

                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(colors.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Image(systemName: "play.fill")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(isActive ? theme.accent : colors.textMuted)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isActive ? colors.surface : colors.surface.opacity(0.62))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isActive ? theme.accent.opacity(0.75) : colors.hairline, lineWidth: isActive ? 1.25 : 1)
            )
        }
        .buttonStyle(SubtlePressStyle())
    }
}
