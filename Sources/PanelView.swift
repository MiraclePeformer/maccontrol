import SwiftUI

/// The control-center panel shown in the popover. Stays open until the user
/// clicks outside; every control updates live.
struct PanelView: View {
    @ObservedObject var state: MenuState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !state.displays.isEmpty {
                sectionHeader("DISPLAYS")
                ForEach(Array(state.displays.enumerated()), id: \.element.id) { index, item in
                    sliderRow(
                        icon: "sun.max.fill",
                        title: item.display.name,
                        value: Binding(
                            get: { item.brightness },
                            set: { state.setBrightness($0, at: index) }
                        )
                    )
                }
                Divider()
            }

            sectionHeader("TEMPERATURE")
            if state.temperatures.cpuAverage == nil && state.temperatures.ssd == nil
                && state.temperatures.battery == nil {
                Text("Sensors not available on this Mac")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            } else {
                temperatureRow(icon: "cpu", title: "CPU",
                               value: state.temperatures.cpuAverage,
                               detail: state.temperatures.cpuHottest.map { "max \(Int($0.rounded()))°" })
                temperatureRow(icon: "internaldrive", title: "SSD", value: state.temperatures.ssd)
                temperatureRow(icon: "battery.75", title: "Battery", value: state.temperatures.battery)
            }
            HStack {
                Text("Thermal Pressure").foregroundColor(.secondary)
                Spacer()
                Text(thermalStateName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(thermalStateColor)
            }

            Divider()

            sectionHeader("SYSTEM")
            HStack {
                Text("Default Browser").foregroundColor(.secondary)
                Spacer()
                Menu {
                    ForEach(state.browsers) { browser in
                        Button(action: { state.setDefaultBrowser(browser) }) {
                            if browser.id == state.currentBrowserPath {
                                Label(browser.name, systemImage: "checkmark")
                            } else {
                                Text(browser.name)
                            }
                        }
                    }
                } label: {
                    Label(state.currentBrowserName, systemImage: "safari")
                }
                .frame(maxWidth: 150)
            }

            Divider()

            sectionHeader("MOUSE JIGGLER")
            Toggle(isOn: Binding(get: { state.jigglerRunning }, set: { _ in state.toggleJiggler() })) {
                Text("Keep Mac awake (jiggle)")
            }
            .toggleStyle(.switch)

            HStack {
                Text("Interval").foregroundColor(.secondary)
                Spacer()
                Menu(MenuState.formatSeconds(state.jigglerInterval)) {
                    Button("15 seconds") { state.setInterval(15) }
                    Button("30 seconds") { state.setInterval(30) }
                    Button("1 minute") { state.setInterval(60) }
                    Button("5 minutes") { state.setInterval(300) }
                    Divider()
                    Button("Custom…") { state.promptCustomInterval() }
                }
                .frame(maxWidth: 110)
            }

            if state.jigglerNeedsPermission {
                Button(action: { state.showAccessibilityHelp() }) {
                    Label("Grant Accessibility Permission", systemImage: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                }
            }

            Divider()

            Toggle(isOn: Binding(get: { state.launchAtLogin }, set: { _ in state.toggleLaunchAtLogin() })) {
                Text("Launch at Login")
            }
            .toggleStyle(.switch)

            HStack {
                Button("About") { state.showAbout() }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 300)
    }

    private var thermalStateName: String {
        switch state.thermalState {
        case .nominal: return "Normal"
        case .fair: return "Fair"
        case .serious: return "Serious"
        case .critical: return "Critical"
        @unknown default: return "Unknown"
        }
    }

    private var thermalStateColor: Color {
        switch state.thermalState {
        case .nominal: return .green
        case .fair: return .yellow
        case .serious: return .orange
        default: return .red
        }
    }

    private func temperatureColor(_ celsius: Double) -> Color {
        switch celsius {
        case ..<60: return .green
        case ..<80: return .yellow
        case ..<95: return .orange
        default: return .red
        }
    }

    @ViewBuilder
    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(.secondary)
            .kerning(0.5)
    }

    @ViewBuilder
    private func temperatureRow(icon: String, title: String, value: Double?, detail: String? = nil) -> some View {
        if let value {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Image(systemName: icon)
                        .foregroundColor(.secondary)
                        .frame(width: 16)
                    Text(title)
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    if let detail {
                        Text(detail)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }
                    Text("\(Int(value.rounded()))°C")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(temperatureColor(value))
                        .monospacedDigit()
                        .frame(minWidth: 40, alignment: .trailing)
                }
                ProgressView(value: min(max(value, 0), 110), total: 110)
                    .tint(temperatureColor(value))
                    .padding(.leading, 24)
            }
        }
    }

    @ViewBuilder
    private func sliderRow(icon: String, title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Spacer()
                Text("\(Int((value.wrappedValue * 100).rounded()))%")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(.secondary)
                    .frame(width: 16)
                Slider(value: value, in: 0...1)
            }
        }
    }
}
