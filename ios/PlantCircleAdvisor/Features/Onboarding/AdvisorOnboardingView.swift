import SwiftUI

struct AdvisorOnboardingView: View {
    @Environment(AppState.self) private var appState

    let sensorService: SensorFusionService
    let onStartAR: () -> Void

    @State private var step: Step = .permissions
    @State private var permissionStatus = SensorFusionService.PermissionStatus(camera: .notDetermined, location: .notDetermined)
    @State private var isRequestingPermissions = false

    var body: some View {
        @Bindable var bindableAppState = appState

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PlantCircleHeroCard(
                        title: "Scan a spot, then shop the right plant",
                        subtitle: "We will quickly set up the room and window context, then open the live AR scan so beginners know exactly what to do.",
                        symbol: "leaf.circle"
                    )

                    stepIndicator

                    switch step {
                    case .permissions:
                        permissionsStep
                    case .context:
                        contextStep(context: $bindableAppState.advisorContext)
                    }
                }
                .padding(16)
            }
            .plantCircleScreen()
            .navigationBarBackButtonHidden(true)
        }
        .interactiveDismissDisabled(true)
        .task {
            permissionStatus = sensorService.currentPermissionStatus()
            if permissionStatus.canStartAR {
                step = .context
            }
        }
    }

    @ViewBuilder
    private var stepIndicator: some View {
        HStack(spacing: 8) {
            indicator(title: "Enable", isActive: step == .permissions)
            indicator(title: "Spot Setup", isActive: step == .context)
            indicator(title: "AR Scan", isActive: false)
        }
    }

    @ViewBuilder
    private func indicator(title: String, isActive: Bool) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(isActive ? .white : PlantCircleTheme.body)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                isActive ? PlantCircleTheme.brand : PlantCircleTheme.surface,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .stroke(isActive ? PlantCircleTheme.brand : PlantCircleTheme.border, lineWidth: 1)
            )
    }

    @ViewBuilder
    private var permissionsStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            PermissionsCard(
                status: permissionStatus,
                isRequesting: isRequestingPermissions
            ) {
                Task {
                    isRequestingPermissions = true
                    let updatedStatus = await sensorService.requestPermissions()
                    await MainActor.run {
                        permissionStatus = updatedStatus
                        isRequestingPermissions = false
                        if updatedStatus.canStartAR {
                            withAnimation(.easeInOut) {
                                step = .context
                            }
                        }
                    }
                }
            } openSettingsAction: {
                sensorService.openSystemSettings()
            }

            advisorTips(
                title: "What happens next",
                lines: [
                    "Choose the room, window direction, and distance to the window.",
                    "We open the AR scan immediately after setup.",
                    "Once the scan meter is full, you submit and go straight to recommendations."
                ]
            )

            if permissionStatus.isCameraDenied {
                Text("Camera access is required before we can open the AR scan.")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .plantCircleCard()
            } else if !permissionStatus.isLocationAuthorized {
                Text("Location is optional. If you skip it, we fall back to your manual window-direction setup.")
                    .font(.footnote)
                    .foregroundStyle(PlantCircleTheme.secondaryText)
                    .plantCircleCard()
            }
        }
    }

    @ViewBuilder
    private func contextStep(context: Binding<SpotContext>) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Step 1 of 2: Describe the spot")
                    .font(.headline)
                    .foregroundStyle(PlantCircleTheme.title)

                Text("These details help us score the AR scan correctly for indoor beginner-friendly plants.")
                    .foregroundStyle(PlantCircleTheme.secondaryText)

                Picker("Room", selection: context.roomType) {
                    ForEach(RoomType.allCases) { room in
                        Text(room.title).tag(room)
                    }
                }

                Picker("Window Direction", selection: context.windowDirection) {
                    ForEach(WindowDirection.allCases) { direction in
                        Text(direction.title).tag(direction)
                    }
                }

                Stepper(value: context.windowDistanceMeters, in: 0.2...8.0, step: 0.1) {
                    Text("Distance to window: \(context.wrappedValue.windowDistanceMeters.formatted(.number.precision(.fractionLength(1))))m")
                }

                Picker("Obstructions", selection: context.obstructionLevel) {
                    ForEach(ObstructionLevel.allCases) { level in
                        Text(level.rawValue.capitalized).tag(level)
                    }
                }
            }
            .plantCircleCard()

            advisorTips(
                title: "How to scan well",
                lines: [
                    "Point the camera at the exact surface where the plant will sit.",
                    "Move the phone slowly for a few seconds so the depth mesh fills in.",
                    "Submit once the progress meter says the scan is ready."
                ]
            )

            HStack(spacing: 10) {
                Button("Back") {
                    withAnimation(.easeInOut) {
                        step = .permissions
                    }
                }
                .buttonStyle(PlantCircleSecondaryButtonStyle())

                Button("Start AR Scan") {
                    Task {
                        let updatedStatus = await sensorService.requestPermissions()
                        await MainActor.run {
                            permissionStatus = updatedStatus
                            guard updatedStatus.canStartAR else { return }
                            appState.completeAdvisorOnboarding()
                            onStartAR()
                        }
                    }
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())
                .disabled(!permissionStatus.canStartAR)
            }
        }
    }

    @ViewBuilder
    private func advisorTips(title: String, lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundStyle(PlantCircleTheme.title)

            ForEach(lines, id: \.self) { line in
                Label {
                    Text(line)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                } icon: {
                    Image(systemName: "leaf.fill")
                        .foregroundStyle(PlantCircleTheme.brand)
                }
            }
        }
        .plantCircleCard()
    }
}

private extension AdvisorOnboardingView {
    enum Step {
        case permissions
        case context
    }
}
