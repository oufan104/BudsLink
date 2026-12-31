import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents

@main
struct BudsLinkWidgetsBundle: WidgetBundle {
    var body: some Widget {
        BudsLiveActivityWidget()
        BudsStatusWidget()
        BudsANCCycleControl()
        BudsTransparencyControl()
        BudsSpatialControl()
        BudsEQControl()
    }
}

// MARK: - 1. 灵动岛与锁屏实时活动 (严格遵守苹果物理挖孔安全区)
struct BudsLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BudsActivityAttributes.self) { context in
            // 锁屏实时活动卡片
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image("BudsThumb")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(.white.opacity(0.14), lineWidth: 0.6))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.deviceName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(context.state.statusLine)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color(white: 0.62))
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("L \(context.state.leftBattery.map { "\($0)%" } ?? "--")")
                        Text("R \(context.state.rightBattery.map { "\($0)%" } ?? "--")")
                    }
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color(red: 0.19, green: 0.82, blue: 0.35))
                }

                ANCButtonsBar(activeMode: context.state.ancMode)
            }
            .padding(14)
            .activityBackgroundTint(.black.opacity(0.88))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                // 展开态左上：耳机缩略图（避开中央挖孔）
                DynamicIslandExpandedRegion(.leading) {
                    Image("BudsThumb")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .padding(.leading, 4)
                }

                // 展开态右上：左右耳电量（避开中央挖孔）
                DynamicIslandExpandedRegion(.trailing) {
                    HStack(spacing: 6) {
                        Text("L \(context.state.leftBattery.map { "\($0)" } ?? "--")")
                        Text("R \(context.state.rightBattery.map { "\($0)" } ?? "--")")
                    }
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color(red: 0.19, green: 0.82, blue: 0.35))
                    .padding(.trailing, 4)
                }

                // 展开态正中：挖孔正下方，安全区充足
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 1) {
                        Text("Xiaomi Buds 5 Pro")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(context.state.statusLine)
                            .font(.system(size: 11))
                            .foregroundStyle(Color(white: 0.6))
                            .lineLimit(1)
                    }
                }

                // 展开态底部：3 个原生可交互按钮
                DynamicIslandExpandedRegion(.bottom) {
                    ANCButtonsBar(activeMode: context.state.ancMode)
                        .padding(.horizontal, 4)
                        .padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: context.state.ancMode.sfSymbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            } compactTrailing: {
                Text(context.state.compactBattery)
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color(red: 0.19, green: 0.82, blue: 0.35))
            } minimal: {
                Image(systemName: "earbuds")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Color(red: 0.19, green: 0.82, blue: 0.35))
            }
            .keylineTint(Color(red: 0.04, green: 0.52, blue: 1.0))
        }
    }
}

private struct ANCButtonsBar: View {
    let activeMode: ANCMode
    private let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)

    private func appEnum(for mode: ANCMode) -> ANCModeAppEnum {
        switch mode {
        case .anc: return .anc
        case .transparency: return .transparency
        case .off: return .off
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            ForEach([ANCMode.anc, .transparency, .off], id: \.rawValue) { mode in
                let isSelected = activeMode == mode
                Button(intent: SetANCIntent(mode: appEnum(for: mode))) {
                    Text(mode.shortLabel)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            isSelected ? appleBlue : .white.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 2. 桌面小组件 (2x2 小号 + 4x2 中号)
struct BudsTimelineEntry: TimelineEntry {
    let date: Date
    let state: BudsState
}

struct BudsTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> BudsTimelineEntry {
        BudsTimelineEntry(date: Date(), state: BudsState(
            leftBattery: 96, rightBattery: 100, caseBattery: 82,
            leftCharging: false, rightCharging: false, caseCharging: false,
            ancMode: .anc, eqMode: .audioEFX, spatialAudio: false,
            isConnected: true, connectionSource: "AF00",
            deviceName: "Xiaomi Buds 5 Pro Wi-Fi", lastUpdated: Date(), peripheralUUID: nil
        ))
    }

    func getSnapshot(in context: Context, completion: @escaping (BudsTimelineEntry) -> Void) {
        completion(BudsTimelineEntry(date: Date(), state: SharedStore.loadState()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BudsTimelineEntry>) -> Void) {
        let entry = BudsTimelineEntry(date: Date(), state: SharedStore.loadState())
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct BudsStatusWidget: Widget {
    let kind = "BudsStatusWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BudsTimelineProvider()) { entry in
            BudsStatusWidgetView(state: entry.state)
                .containerBackground(for: .widget) {
                    Color.black
                }
        }
        .configurationDisplayName("BudsLink 耳机状态")
        .description("实时查看左耳、右耳与充电盒电量，中号支持一键切换降噪。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct BudsStatusWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let state: BudsState
    private let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)
    private let appleGreen = Color(red: 0.19, green: 0.82, blue: 0.35)

    var body: some View {
        if family == .systemSmall {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image("BudsThumb")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 38, height: 38)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Spacer()
                    Text(state.ancMode.shortLabel)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(appleBlue)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(appleBlue.opacity(0.18), in: Capsule())
                }

                Spacer()

                VStack(spacing: 6) {
                    batteryBar(label: "L", value: state.leftBattery)
                    batteryBar(label: "R", value: state.rightBattery)
                    batteryBar(label: "盒", value: state.caseBattery)
                }
            }
            .padding(2)
        } else {
            HStack(spacing: 12) {
                HStack(spacing: 10) {
                    Image("BudsThumb")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 62, height: 62)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 4) {
                            Text("L").foregroundStyle(Color(white: 0.55))
                            Text(state.leftBattery.map { "\($0)%" } ?? "--").foregroundStyle(.white)
                        }
                        HStack(spacing: 4) {
                            Text("R").foregroundStyle(Color(white: 0.55))
                            Text(state.rightBattery.map { "\($0)%" } ?? "--").foregroundStyle(.white)
                        }
                        HStack(spacing: 4) {
                            Text("盒").foregroundStyle(Color(white: 0.55))
                            Text(state.caseBattery.map { "\($0)%" } ?? "--").foregroundStyle(.white)
                        }
                    }
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                }

                Spacer(minLength: 4)

                VStack(spacing: 6) {
                    ForEach([ANCMode.anc, .transparency, .off], id: \.rawValue) { mode in
                        let isSelected = state.ancMode == mode
                        let enumVal: ANCModeAppEnum = mode == .anc ? .anc : (mode == .transparency ? .transparency : .off)
                        Button(intent: SetANCIntent(mode: enumVal)) {
                            Text(mode.shortLabel)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    isSelected ? appleBlue : .white.opacity(0.12),
                                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(width: 96)
            }
            .padding(2)
        }
    }

    private func batteryBar(label: String, value: Int?) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color(white: 0.58))
                .frame(width: 12, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.12))
                    Capsule()
                        .fill(value.map { $0 <= 25 ? Color.orange : appleGreen } ?? .clear)
                        .frame(width: geo.size.width * CGFloat(max(0, min(100, value ?? 0))) / 100.0)
                }
            }
            .frame(height: 5)
            Text(value.map { "\($0)" } ?? "--")
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 24, alignment: .trailing)
        }
    }
}

// MARK: - 3. iOS 18+ 控制中心原生按钮 (ControlWidget)
struct BudsANCCycleControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.anc_cycle") {
            ControlWidgetButton(action: CycleANCIntent()) {
                Label("降噪循环", systemImage: "ear.badge.waveform")
            }
        }
        .displayName("耳机降噪循环")
        .description("一键在降噪 / 通透 / 关闭之间循环切换")
    }
}

struct BudsTransparencyControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.transparency") {
            ControlWidgetButton(action: ToggleTransparencyIntent()) {
                Label("通透模式", systemImage: "waveform.badge.mic")
            }
        }
        .displayName("通透模式")
        .description("在通透模式与降噪模式间快速切换")
    }
}

struct BudsSpatialControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.spatial") {
            ControlWidgetButton(action: ToggleSpatialIntent()) {
                Label("沉浸声", systemImage: "spatial.capture.fill")
            }
        }
        .displayName("沉浸声开关")
        .description("开启或关闭 Xiaomi Buds 5 Pro 空间音频")
    }
}

struct BudsEQControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.eq") {
            ControlWidgetButton(action: ToggleEQIntent()) {
                Label("哈曼音效", systemImage: "slider.vertical.3")
            }
        }
        .displayName("哈曼音效切换")
        .description("在 Harman AudioEFX 与哈曼大师调音间切换")
    }
}
