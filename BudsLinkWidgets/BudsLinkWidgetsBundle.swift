import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents

@main
struct BudsLinkWidgetsBundle: WidgetBundle {
    var body: some Widget {
        BudsLiveActivityWidget()
        BudsStatusWidget()
        BudsTransparencyOnlyControl()
        BudsANCOnlyControl()
        BudsOffOnlyControl()
        BudsANCCycleControl()
        BudsSpatialControl()
        BudsEQControl()
    }
}

// MARK: - iOS 26 液态玻璃胶囊兼容扩展 (Widget Extension 侧)
private extension View {
    @ViewBuilder
    func widgetGlassCapsule(tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            if let tint {
                self.glassEffect(.regular.tint(tint), in: .capsule)
            } else {
                self.glassEffect(.regular, in: .capsule)
            }
        } else {
            self
                .background(Capsule().fill(tint ?? .white.opacity(0.14)))
                .overlay(Capsule().stroke(.white.opacity(0.22), lineWidth: 0.7))
        }
    }
}

// MARK: - 1. 灵动岛与锁屏实时活动 (锁屏启用 iOS 26 原厂 Liquid Glass 透明折射)
struct BudsLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BudsActivityAttributes.self) { context in
            // 锁屏实时活动卡片：.activityBackgroundTint(.clear) 让系统原厂液态玻璃直接折射壁纸
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Image("BudsThumb")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 42, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(.white.opacity(0.18), lineWidth: 0.6))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.deviceName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(context.state.statusLine)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("L \(context.state.leftBattery.map { "\($0)%" } ?? "--")")
                        Text("R \(context.state.rightBattery.map { "\($0)%" } ?? "--")")
                    }
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color(red: 0.22, green: 0.88, blue: 0.4))
                }

                ListeningModeCapsuleBar(activeMode: context.state.ancMode)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .activityBackgroundTint(.clear)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image("BudsThumb")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 34, height: 34)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .padding(.leading, 4)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    HStack(spacing: 6) {
                        Text("L \(context.state.leftBattery.map { "\($0)" } ?? "--")")
                        Text("R \(context.state.rightBattery.map { "\($0)" } ?? "--")")
                    }
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color(red: 0.22, green: 0.88, blue: 0.4))
                    .padding(.trailing, 4)
                }

                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 1) {
                        Text("Xiaomi Buds 5 Pro")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(context.state.statusLine)
                            .font(.system(size: 11))
                            .foregroundStyle(Color(white: 0.65))
                            .lineLimit(1)
                    }
                }

                DynamicIslandExpandedRegion(.bottom) {
                    ListeningModeCapsuleBar(activeMode: context.state.ancMode, compact: true)
                        .padding(.horizontal, 4)
                        .padding(.top, 4)
                }
            } compactLeading: {
                ListeningModeIcon(mode: context.state.ancMode, size: 17, color: .white)
            } compactTrailing: {
                Text(context.state.compactBattery)
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color(red: 0.22, green: 0.88, blue: 0.4))
            } minimal: {
                ListeningModeIcon(mode: context.state.ancMode, size: 16, color: Color(red: 0.22, green: 0.88, blue: 0.4))
            }
            .keylineTint(Color(red: 0.04, green: 0.52, blue: 1.0))
        }
    }
}

/// 苹果原生毛玻璃/液态玻璃胶囊聆听模式栏（左：通透模式 ｜ 中：降噪 ｜ 右：关闭）
private struct ListeningModeCapsuleBar: View {
    let activeMode: ANCMode
    var compact: Bool = false

    private let orderedModes: [ANCMode] = [.transparency, .anc, .off]
    private let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)

    private func appEnum(for mode: ANCMode) -> ANCModeAppEnum {
        switch mode {
        case .transparency: return .transparency
        case .anc: return .anc
        case .off: return .off
        }
    }

    private func label(for mode: ANCMode) -> String {
        switch mode {
        case .transparency: return "通透模式"
        case .anc: return "降噪"
        case .off: return "关闭"
        }
    }

    var body: some View {
        VStack(spacing: compact ? 4 : 6) {
            HStack(spacing: 4) {
                ForEach(orderedModes, id: \.rawValue) { mode in
                    let isSelected = activeMode == mode
                    Button(intent: SetANCIntent(mode: appEnum(for: mode))) {
                        ListeningModeIcon(
                            mode: mode,
                            size: compact ? 22 : 25,
                            color: isSelected ? .white : .white.opacity(0.88)
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: compact ? 36 : 42)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(appleBlue)
                                    .overlay(
                                        Capsule().stroke(.white.opacity(0.28), lineWidth: 0.6)
                                    )
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(
                Capsule()
                    .fill(.white.opacity(0.14))
                    .overlay(
                        Capsule().stroke(.white.opacity(0.24), lineWidth: 0.75)
                    )
            )

            HStack(spacing: 0) {
                ForEach(orderedModes, id: \.rawValue) { mode in
                    let isSelected = activeMode == mode
                    Text(label(for: mode))
                        .font(.system(size: compact ? 10.5 : 11.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.68))
                        .frame(maxWidth: .infinity)
                }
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
    /// 零 App Groups 跨进程同步：优先借道 ActivityKit 读取主 App 实时推送的灵动岛状态
    private func resolveCurrentState() -> BudsState {
        var state = SharedStore.loadState()
        if let activity = Activity<BudsActivityAttributes>.activities.first {
            let live = activity.content.state
            state.leftBattery = live.leftBattery ?? state.leftBattery
            state.rightBattery = live.rightBattery ?? state.rightBattery
            state.caseBattery = live.caseBattery ?? state.caseBattery
            state.eqMode = live.eqMode
            state.spatialAudio = live.spatialAudio
            state.isConnected = live.isConnected
            // 如果灵动岛状态与本地存储不同，优先取较新的（小组件刚点击后的 10 秒内以本地为准）
            if Date().timeIntervalSince(state.lastUpdated) > 10 {
                state.ancMode = live.ancMode
            }
        }
        return state
    }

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
        completion(BudsTimelineEntry(date: Date(), state: resolveCurrentState()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BudsTimelineEntry>) -> Void) {
        let entry = BudsTimelineEntry(date: Date(), state: resolveCurrentState())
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
                    Color.black.opacity(0.86)
                }
        }
        .configurationDisplayName("BudsLink 耳机状态")
        .description("实时查看左耳、右耳与充电盒电量，中号内置胶囊切换栏。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct BudsStatusWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let state: BudsState
    private let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)
    private let appleGreen = Color(red: 0.22, green: 0.88, blue: 0.4)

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
                    ListeningModeIcon(mode: state.ancMode, size: 22, color: appleBlue)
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
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Image("BudsThumb")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Xiaomi Buds 5 Pro Wi-Fi")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(state.statusSummary)
                            .font(.system(size: 11))
                            .foregroundStyle(Color(white: 0.65))
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("L \(state.leftBattery.map { "\($0)%" } ?? "--")")
                        Text("R \(state.rightBattery.map { "\($0)%" } ?? "--")")
                    }
                    .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                    .foregroundStyle(appleGreen)
                }

                ListeningModeCapsuleBar(activeMode: state.ancMode, compact: true)
            }
            .padding(2)
        }
    }

    private func batteryBar(label: String, value: Int?) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color(white: 0.6))
                .frame(width: 12, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.14))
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

// MARK: - 3. iOS 控制中心按钮（100% 原生内置 SF Symbols，彻底杜绝 "?" 图标）
struct BudsTransparencyOnlyControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.set_transparency") {
            ControlWidgetButton(action: SetANCIntent(mode: .transparency)) {
                Label("通透模式", systemImage: "person.and.background.dotted")
            }
        }
        .displayName("通透模式")
        .description("一键切到通透模式（建议摆在音量条下方第 1 格）")
    }
}

struct BudsANCOnlyControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.set_anc") {
            ControlWidgetButton(action: SetANCIntent(mode: .anc)) {
                Label("降噪", systemImage: "person.crop.circle.fill")
            }
        }
        .displayName("降噪")
        .description("一键切到主动降噪（建议摆在音量条下方第 2 格）")
    }
}

struct BudsOffOnlyControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.set_off") {
            ControlWidgetButton(action: SetANCIntent(mode: .off)) {
                Label("关闭", systemImage: "person.fill")
            }
        }
        .displayName("关闭降噪")
        .description("一键关闭降噪与通透（建议摆在音量条下方第 3 格）")
    }
}

struct BudsANCCycleControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.anc_cycle") {
            ControlWidgetButton(action: CycleANCIntent()) {
                Label("聆听循环", systemImage: "earbuds")
            }
        }
        .displayName("聆听模式循环")
        .description("单键在通透模式 / 降噪 / 关闭之间循环切换")
    }
}

struct BudsSpatialControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.spatial") {
            ControlWidgetButton(action: ToggleSpatialIntent()) {
                Label("沉浸声", systemImage: "person.wave.2.fill")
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
