// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import SwiftUI

private enum OnboardingStep {
    case welcome, cache, listenBrainz, externalProviders, complete
}

struct OnboardingView: View {
    @Environment(\.appContainer) private var container
    @State private var step: OnboardingStep = .welcome
    @AppStorage("onboardingComplete") private var onboardingComplete = false

    var body: some View {
        Group {
            switch step {
            case .welcome:
                OnboardingWelcomeView(onServerConnected: { step = .cache })
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing),
                        removal: .move(edge: .leading)
                    ))
            case .cache:
                OnboardingCacheStepView(
                    onSkip: { step = .listenBrainz },
                    onContinue: { step = .listenBrainz }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing),
                    removal: .move(edge: .leading)
                ))
            case .listenBrainz:
                OnboardingListenBrainzStepView(
                    onSkip: { step = .externalProviders },
                    onContinue: { step = .externalProviders }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing),
                    removal: .move(edge: .leading)
                ))
            case .externalProviders:
                OnboardingExternalProvidersStepView(
                    onSkip: { step = .complete },
                    onContinue: { step = .complete }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing),
                    removal: .move(edge: .leading)
                ))
            case .complete:
                OnboardingCompleteView(onComplete: { onboardingComplete = true })
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing),
                        removal: .move(edge: .leading)
                    ))
            }
        }
        #if os(iOS)
        .frame(maxWidth: CassetteLayout.onboardingMaximum)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CassetteColors.backgroundPrimary.ignoresSafeArea())
        #endif
        // No preferredColorScheme: onboarding follows the system appearance like the rest of the
        // app (see Settings > Appearance). Pinning it dark here made the SwiftUI content dark on
        // macOS while the window chrome and the Add Server sheet stayed light.
        .animation(.easeInOut(duration: 0.3), value: step)
        .task {
            // Existing users upgrading: server already set, skip all onboarding steps.
            if container?.serverState.activeServer != nil {
                onboardingComplete = true
            }
        }
    }
}

#Preview {
    OnboardingView()
}
