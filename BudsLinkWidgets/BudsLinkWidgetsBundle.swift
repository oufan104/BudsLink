import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents

// MARK: - 主 WidgetBundle（通过子 Bundle 拆分，规避 WidgetBundleBuilder 10 项上限）
@main
struct BudsLinkWidgetsBundle: WidgetBundle {
    var body: some Widget {
        BudsLiveActivityWidget()
        BudsStatusWidget()
        BudsFindWidget()
        BudsListeningControlsBundle()
        BudsUtilityControlsBundle()
    }
}

struct BudsListeningControlsBundle: WidgetBundle {
    var body: some Widget {
        BudsQuickANCTransControl()
        BudsTransparencySubModeControl()
        BudsANCLevelControl()
        BudsOffOnlyControl()
        BudsANCCycleControl()
    }
}

struct BudsUtilityControlsBundle: WidgetBundle {
    var body: some Widget {
        BudsRecordingControl()
        BudsFindBothControl()
        BudsFindLeftControl()
        BudsFindRightControl()
        BudsSpatialControl()
        BudsEQControl()
    }
}

// MARK: - 1. 灵动岛与锁屏实时活动 (锁屏启用 iOS 26 原厂 Liquid Glass 透明折射)
struct BudsLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BudsActivityAttributes.self) { context in
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Image("BudsThumb")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .shadow(color: .black.opacity(0.42), radius: 5, y: 2)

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

                ListeningModeCapsuleBar(activeMode: context.state.ancMode, compact: false, useWidgetIntent: false)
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
                        .frame(width: 38, height: 38)
                        .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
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
                    ListeningModeCapsuleBar(activeMode: context.state.ancMode, compact: true, useWidgetIntent: false)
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

/// 苹果原生胶囊聆听模式栏（左：通透模式 ｜ 中：降噪 ｜ 右：关闭）
/// 灵动岛/锁屏使用 SetANCIntent（主 App 进程）；桌面小组件使用 WidgetSetANCIntent（扩展进程即时刷新蓝块）
private struct ListeningModeCapsuleBar: View {
    let activeMode: ANCMode
    var compact: Bool = false
    var useWidgetIntent: Bool = false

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

    @ViewBuilder
    private func modeButton(for mode: ANCMode) -> some View {
        let isSelected = activeMode == mode
        let content = ListeningModeIcon(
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

        if useWidgetIntent {
            Button(intent: WidgetSetANCIntent(mode: appEnum(for: mode))) {
                content
            }
            .buttonStyle(.plain)
        } else {
            Button(intent: SetANCIntent(mode: appEnum(for: mode))) {
                content
            }
            .buttonStyle(.plain)
        }
    }

    var body: some View {
        VStack(spacing: compact ? 4 : 6) {
            HStack(spacing: 4) {
                ForEach(orderedModes, id: \.rawValue) { mode in
                    modeButton(for: mode)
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

// MARK: - 2. 桌面状态小组件 (2x2 小号 + 4x2 中号)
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
                    Color.black.opacity(0.88)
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
                        .frame(width: 40, height: 40)
                        .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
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
                        .frame(width: 46, height: 46)
                        .shadow(color: .black.opacity(0.4), radius: 4, y: 2)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Xiaomi Buds 5 Pro Wi-Fi")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(state.statusSummary)
                            .font(.system(size: 11))
                            .foregroundStyle(Color(white: 0.65))
                            .lineLimit(1)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("L \(state.leftBattery.map { "\($0)%" } ?? "--")")
                        Text("R \(state.rightBattery.map { "\($0)%" } ?? "--")")
                    }
                    .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                    .foregroundStyle(appleGreen)
                }

                ListeningModeCapsuleBar(activeMode: state.ancMode, compact: true, useWidgetIntent: true)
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

// MARK: - 3. 桌面 2x2 查找耳机小组件（上：两侧耳机 ｜ 下左：仅左侧 ｜ 下右：仅右侧）
struct BudsFindWidget: Widget {
    let kind = "BudsFindWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BudsTimelineProvider()) { entry in
            BudsFindWidgetView(state: entry.state)
                .containerBackground(for: .widget) {
                    ZStack {
                        Color.black
                        RadialGradient(
                            colors: [
                                (entry.state.isRingingAny ? Color.orange : Color(red: 0.04, green: 0.52, blue: 1.0)).opacity(0.28),
                                .clear
                            ],
                            center: .top,
                            startRadius: 8,
                            endRadius: 140
                        )
                    }
                }
        }
        .configurationDisplayName("查找耳机 (2×2)")
        .description("苹果 Find My 风格：上方一键响铃双耳，下方独立控制左耳与右耳。")
        .supportedFamilies([.systemSmall])
    }
}

private struct BudsFindWidgetView: View {
    let state: BudsState
    private let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)
    private let appleOrange = Color(red: 1.0, green: 0.58, blue: 0.0)

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("查找耳机")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                Spacer()
                HStack(spacing: 4) {
                    Circle()
                        .fill(state.isRingingAny ? appleOrange : Color(red: 0.22, green: 0.88, blue: 0.4))
                        .frame(width: 5.5, height: 5.5)
                    Text(state.isRingingAny ? "响铃中" : "就绪")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.66))
                }
            }

            // 上半区：两侧耳机全宽按钮
            Button(intent: WidgetFindBudsIntent(target: .both)) {
                HStack(spacing: 9) {
                    ZStack {
                        Circle()
                            .fill(state.isRingingBoth ? appleOrange : appleBlue.opacity(0.26))
                            .frame(width: 34, height: 34)
                        Image(systemName: "bell.and.waves.left.and.right.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("两侧耳机")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(state.isRingingBoth ? "响铃中 · 点击停止" : "点击播放铃声")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(state.isRingingBoth ? appleOrange : .white.opacity(0.58))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 9)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(state.isRingingBoth ? appleOrange.opacity(0.24) : .white.opacity(0.09))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(state.isRingingBoth ? appleOrange.opacity(0.65) : .white.opacity(0.14), lineWidth: 0.75)
                )
            }
            .buttonStyle(.plain)

            // 下半区：仅左侧 / 仅右侧对称按钮
            HStack(spacing: 8) {
                sideFindButton(
                    target: .left,
                    symbol: "l.circle.fill",
                    title: "仅左侧",
                    isRinging: state.ringingLeft
                )
                sideFindButton(
                    target: .right,
                    symbol: "r.circle.fill",
                    title: "仅右侧",
                    isRinging: state.ringingRight
                )
            }
        }
        .padding(1)
    }

    private func sideFindButton(target: FindBudsTargetAppEnum, symbol: String, title: String, isRinging: Bool) -> some View {
        Button(intent: WidgetFindBudsIntent(target: target)) {
            VStack(spacing: 3.5) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(isRinging ? appleOrange : appleBlue)
                Text(isRinging ? "点击停止" : title)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(isRinging ? 1.0 : 0.88))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isRinging ? appleOrange.opacity(0.24) : .white.opacity(0.09))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isRinging ? appleOrange.opacity(0.65) : .white.opacity(0.14), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 4. 控制中心状态读取器（直接在扩展进程读取 SharedStore，瞬时更新高亮与副标题）
private struct BudsControlValueProvider: ControlValueProvider {
    var previewValue: BudsState {
        BudsState.initial
    }

    func currentValue() async throws -> BudsState {
        SharedStore.loadState()
    }
}

// MARK: - 5. 聆听模式控制中心组件（支持在编辑模式下自由拉成 2x1 长条或 2x2 大块）
struct BudsQuickANCTransControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "com.oufan.budslink.control.quick_anc_trans",
            provider: BudsControlValueProvider()
        ) { state in
            let isANC = state.ancMode == .anc
            ControlWidgetToggle(
                "降噪 / 通透",
                isOn: isANC,
                action: SetQuickANCTransIntent()
            ) { isOn in
                Label(
                    isOn ? "深度降噪" : "环境通透",
                    systemImage: isOn ? "person.crop.circle.fill" : "person.and.background.dotted"
                )
            }
            .tint(Color(red: 0.04, green: 0.52, blue: 1.0))
        }
        .displayName("降噪 / 通透 (2×1)")
        .description("一键在深度降噪与环境增强通透间切换（编辑模式右下角可拉成 2×1）")
    }
}

struct BudsTransparencySubModeControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "com.oufan.budslink.control.trans_submode",
            provider: BudsControlValueProvider()
        ) { state in
            let isVoice = (state.ancMode == .transparency && state.transparencySubMode == .voiceEnhance)
            ControlWidgetToggle(
                "通透增强",
                isOn: isVoice,
                action: SetTransparencySubModeIntent()
            ) { isOn in
                Label(
                    isOn ? "人声增强" : "环境增强",
                    systemImage: isOn ? "person.wave.2.fill" : "person.and.background.dotted"
                )
            }
            .tint(.cyan)
        }
        .displayName("通透增强 (2×1)")
        .description("在人声增强通透与环境增强通透间切换（建议拉成 2×1）")
    }
}

struct BudsANCLevelControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "com.oufan.budslink.control.anc_level",
            provider: BudsControlValueProvider()
        ) { state in
            let isDeep = (state.ancMode == .anc && state.ancLevel == .deep)
            ControlWidgetToggle(
                "降噪深度",
                isOn: isDeep,
                action: SetANCLevelIntent()
            ) { isOn in
                Label(
                    isOn ? "深度降噪" : "轻度降噪",
                    systemImage: isOn ? "waveform.circle.fill" : "waveform.circle"
                )
            }
            .tint(.indigo)
        }
        .displayName("降噪强度 (2×1)")
        .description("在深度降噪与轻度降噪间切换（建议拉成 2×1）")
    }
}

struct BudsOffOnlyControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.oufan.budslink.control.set_off") {
            ControlWidgetButton(action: WidgetSetANCIntent(mode: .off)) {
                Label("关闭降噪", systemImage: "person.fill")
            }
        }
        .displayName("关闭降噪")
        .description("一键关闭降噪与通透")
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

// MARK: - 6. 录音 / 查找耳机 2x2 拼装三件套 / 音效控制中心组件
struct BudsRecordingControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "com.oufan.budslink.control.recording",
            provider: BudsControlValueProvider()
        ) { state in
            ControlWidgetToggle(
                "耳机录音",
                isOn: state.isRecording,
                action: SetRecordingIntent()
            ) { isOn in
                Label(
                    isOn ? "正在录音" : "已停止",
                    systemImage: isOn ? "mic.fill" : "mic.slash.fill"
                )
            }
            .tint(.red)
        }
        .displayName("耳机独立录音 (2×1)")
        .description("一键开启或停止 Xiaomi Buds 5 Pro 独立录音（建议拉成 2×1）")
    }
}

struct BudsFindBothControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "com.oufan.budslink.control.find_both",
            provider: BudsControlValueProvider()
        ) { state in
            ControlWidgetToggle(
                "查找双耳",
                isOn: state.isRingingBoth,
                action: SetFindBothIntent()
            ) { isOn in
                Label(
                    isOn ? "双耳响铃中" : "两侧耳机",
                    systemImage: "bell.and.waves.left.and.right.fill"
                )
            }
            .tint(.orange)
        }
        .displayName("查找双耳 (2×1 顶栏)")
        .description("建议拉成 2×1 摆在查找区上方，下面并排左耳和右耳拼成 2×2")
    }
}

struct BudsFindLeftControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "com.oufan.budslink.control.find_left",
            provider: BudsControlValueProvider()
        ) { state in
            ControlWidgetToggle(
                "仅左侧",
                isOn: state.ringingLeft,
                action: SetFindLeftIntent()
            ) { isOn in
                Label(
                    isOn ? "左耳响铃" : "仅左侧",
                    systemImage: "l.circle.fill"
                )
            }
            .tint(.orange)
        }
        .displayName("查找左耳 (1×1 左下)")
        .description("仅左耳响铃，建议与右耳并排摆在查找双耳下方")
    }
}

struct BudsFindRightControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "com.oufan.budslink.control.find_right",
            provider: BudsControlValueProvider()
        ) { state in
            ControlWidgetToggle(
                "仅右侧",
                isOn: state.ringingRight,
                action: SetFindRightIntent()
            ) { isOn in
                Label(
                    isOn ? "右耳响铃" : "仅右侧",
                    systemImage: "r.circle.fill"
                )
            }
            .tint(.orange)
        }
        .displayName("查找右耳 (1×1 右下)")
        .description("仅右耳响铃，建议与左耳并排摆在查找双耳下方")
    }
}

struct BudsSpatialControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "com.oufan.budslink.control.spatial",
            provider: BudsControlValueProvider()
        ) { state in
            ControlWidgetToggle(
                "沉浸声",
                isOn: state.spatialAudio,
                action: SetSpatialControlIntent()
            ) { isOn in
                Label(
                    isOn ? "已开启" : "已关闭",
                    systemImage: "person.wave.2.fill"
                )
            }
            .tint(Color(red: 0.04, green: 0.52, blue: 1.0))
        }
        .displayName("沉浸声开关")
        .description("开启或关闭 Xiaomi Buds 5 Pro 空间音频")
    }
}

struct BudsEQControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "com.oufan.budslink.control.eq",
            provider: BudsControlValueProvider()
        ) { state in
            ControlWidgetToggle(
                "哈曼音效",
                isOn: state.eqMode == .harmanMaster,
                action: SetHarmanMasterControlIntent()
            ) { isOn in
                Label(
                    isOn ? "哈曼大师" : "AudioEFX",
                    systemImage: "slider.vertical.3"
                )
            }
            .tint(.purple)
        }
        .displayName("哈曼音效切换")
        .description("在 Harman AudioEFX 与哈曼大师调音间切换")
    }
}
