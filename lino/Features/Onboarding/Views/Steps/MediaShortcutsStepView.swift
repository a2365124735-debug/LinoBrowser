import SwiftUI

struct MediaShortcutsStepView: View {
    @ObservedObject var viewModel: OnboardingViewModel
    @ObservedObject private var settings = SettingsStore.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.theme) private var theme

    private var colors: OnboardingColors { OnboardingColors(colorScheme: colorScheme) }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 5) {
                Text("Media PiP & Fast Shortcuts")
                    .font(.system(size: 24, weight: .semibold))
                    .tracking(-0.4)
                    .foregroundStyle(colors.textPrimary)

                Text("Control audio from the sidebar, auto-pop Picture-in-Picture on tab switch, copy URLs with ⌘⇧C, and cycle tabs with ⌃Tab.")
                    .font(.system(size: 13))
                    .foregroundStyle(colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 660)
            }

            HStack(spacing: 12) {
                // Real Auto-PiP preference toggle
                HStack(spacing: 12) {
                    Image(systemName: "pip.enter")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(settings.autoPiPEnabled ? theme.accent : colors.textSecondary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Auto Picture-in-Picture on tab switch")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(colors.textPrimary)
                            .lineLimit(1)
                        Text("Keeps playing video visible when you switch tabs")
                            .font(.system(size: 11))
                            .foregroundStyle(colors.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 6)

                    Toggle("", isOn: Binding(
                        get: { settings.autoPiPEnabled },
                        set: { newValue in
                            performHapticFeedback(pattern: .levelChange)
                            settings.autoPiPEnabled = newValue
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .tint(theme.accent)
                }
                .padding(.horizontal, 14)
                .frame(height: 54)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(colors.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(colors.hairline, lineWidth: 1)
                )

                // Interactive live demo triggers for the real Lino preview below
                HStack(spacing: 6) {
                    demoTriggerButton(
                        action: .pip,
                        icon: "pip.fill",
                        label: L10n.string("Auto PiP")
                    )
                    demoTriggerButton(
                        action: .copyURL,
                        icon: "link",
                        label: "⌘⇧C"
                    )
                    demoTriggerButton(
                        action: .tabSwitcher,
                        icon: "rectangle.stack",
                        label: "⌃Tab"
                    )
                }
            }
            .frame(maxWidth: 740)
        }
    }

    private func demoTriggerButton(
        action: OnboardingShortcutDemoAction,
        icon: String,
        label: String
    ) -> some View {
        let isActive = viewModel.demoShortcutAction == action

        return Button {
            performHapticFeedback(pattern: .alignment)
            viewModel.demoShortcutAction = action
            viewModel.demoShortcutTrigger += 1
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isActive ? theme.accent : colors.textPrimary)
            .padding(.horizontal, 11)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isActive ? colors.surface : colors.surface.opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isActive ? theme.accent : colors.hairline, lineWidth: isActive ? 1.5 : 1)
            )
        }
        .buttonStyle(SubtlePressStyle())
    }
}
