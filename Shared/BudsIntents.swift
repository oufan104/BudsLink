import Foundation
import AppIntents
import WidgetKit
import ActivityKit

public enum ANCModeAppEnum: String, AppEnum {
    case transparency
    case anc
    case off

    public static var typeDisplayRepresentation: TypeDisplayRepresentation = "聆听模式"
    public static var caseDisplayRepresentations: [ANCModeAppEnum: DisplayRepresentation] = [
        .transparency: "通透模式",
        .anc: "降噪",
        .off: "关闭"
    ]

    public var mode: ANCMode {
        switch self {
        case .transparency: return .transparency
        case .anc: return .anc
        case .off: return .off
        }
    }
}

public enum TransparencySubModeAppEnum: String, AppEnum {
    case standard
    case voiceEnhance
    case ambientEnhance

    public static var typeDisplayRepresentation: TypeDisplayRepresentation = "通透增强"
    public static var caseDisplayRepresentations: [TransparencySubModeAppEnum: DisplayRepresentation] = [
        .standard: "标准通透",
        .voiceEnhance: "人声增强",
        .ambientEnhance: "环境增强"
    ]

    public var subMode: TransparencySubMode {
        switch self {
        case .standard: return .standard
        case .voiceEnhance: return .voiceEnhance
        case .ambientEnhance: return .ambientEnhance
        }
    }
}

public enum ANCLevelAppEnum: String, AppEnum {
    case light
    case balanced
    case deep

    public static var typeDisplayRepresentation: TypeDisplayRepresentation = "降噪深度"
    public static var caseDisplayRepresentations: [ANCLevelAppEnum: DisplayRepresentation] = [
        .light: "轻度降噪",
        .balanced: "均衡降噪",
        .deep: "深度降噪"
    ]

    public var level: ANCLevel {
        switch self {
        case .light: return .light
        case .balanced: return .balanced
        case .deep: return .deep
        }
    }
}

public enum FindBudsTargetAppEnum: String, AppEnum {
    case both
    case left
    case right

    public static var typeDisplayRepresentation: TypeDisplayRepresentation = "查找目标"
    public static var caseDisplayRepresentations: [FindBudsTargetAppEnum: DisplayRepresentation] = [
        .both: "两侧耳机",
        .left: "仅左侧",
        .right: "仅右侧"
    ]

    public var target: FindBudsTarget {
        switch self {
        case .both: return .both
        case .left: return .left
        case .right: return .right
        }
    }
}

// MARK: - 灵动岛与锁屏专用（AudioPlaybackIntent：在主 App 进程执行，直接同步灵动岛）

public struct SetANCIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "设置聆听模式"
    public static var description = IntentDescription("切换 Xiaomi Buds 5 Pro Wi-Fi 的通透模式、降噪或关闭。")
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "模式")
    public var mode: ANCModeAppEnum

    public init() {
        self.mode = .anc
    }

    public init(mode: ANCModeAppEnum) {
        self.mode = mode
    }

    public func perform() async throws -> some IntentResult {
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setANC(mode.mode), timeout: 5.0)
        return .result()
    }
}

public struct CycleANCIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "循环切换聆听模式"
    public static var description = IntentDescription("在通透模式、降噪与关闭之间一键循环切换。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedStore.loadState().ancMode
        let next: ANCMode
        switch current {
        case .transparency: next = .anc
        case .anc: next = .off
        case .off: next = .transparency
        }
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setANC(next), timeout: 5.0)
        return .result()
    }
}

public struct ToggleTransparencyIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "切换通透模式"
    public static var description = IntentDescription("在通透模式与降噪之间快速切换。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedStore.loadState().ancMode
        let target: ANCMode = (current == .transparency) ? .anc : .transparency
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setANC(target), timeout: 5.0)
        return .result()
    }
}

public struct ToggleEQIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "切换哈曼音效"
    public static var description = IntentDescription("在 Harman AudioEFX 与哈曼大师调音之间切换。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedStore.loadState().eqMode
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setEQ(current.toggled), timeout: 5.0)
        return .result()
    }
}

public struct ToggleSpatialIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "切换沉浸声"
    public static var description = IntentDescription("开启或关闭 Xiaomi Buds 5 Pro Wi-Fi 空间沉浸声。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedStore.loadState().spatialAudio
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setSpatial(!current), timeout: 5.0)
        return .result()
    }
}

// MARK: - 桌面小组件专用（普通 AppIntent：在 Widget Extension 进程内执行，读写扩展自身 UserDefaults 立即刷新）

public struct WidgetSetANCIntent: AppIntent {
    public static var title: LocalizedStringResource = "小组件切换聆听模式"
    public static var description = IntentDescription("直接在小组件扩展进程内切换聆听模式并即时更新蓝块状态。")
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "模式")
    public var mode: ANCModeAppEnum

    public init() {
        self.mode = .anc
    }

    public init(mode: ANCModeAppEnum) {
        self.mode = mode
    }

    public func perform() async throws -> some IntentResult {
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setANC(mode.mode), timeout: 5.0)
        return .result()
    }
}

public struct WidgetSetTransparencySubModeIntent: AppIntent {
    public static var title: LocalizedStringResource = "小组件设置通透模式"
    public static var description = IntentDescription("在桌面小组件内直接切换到指定通透增强档位。")
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "通透模式")
    public var subMode: TransparencySubModeAppEnum

    public init() {
        self.subMode = .ambientEnhance
    }

    public init(subMode: TransparencySubModeAppEnum) {
        self.subMode = subMode
    }

    public func perform() async throws -> some IntentResult {
        _ = await BudsBLEManager.shared.sendOneShotCommand(
            .setTransparencyWithSubMode(subMode.subMode),
            timeout: 5.0
        )
        return .result()
    }
}

public struct WidgetSetANCLevelIntent: AppIntent {
    public static var title: LocalizedStringResource = "小组件设置降噪深度"
    public static var description = IntentDescription("在桌面小组件内直接切换到轻度、均衡或深度降噪。")
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "降噪深度")
    public var level: ANCLevelAppEnum

    public init() {
        self.level = .deep
    }

    public init(level: ANCLevelAppEnum) {
        self.level = level
    }

    public func perform() async throws -> some IntentResult {
        _ = await BudsBLEManager.shared.sendOneShotCommand(
            .setANCWithLevel(level.level),
            timeout: 5.0
        )
        return .result()
    }
}

public struct WidgetToggleRecordingIntent: AppIntent {
    public static var title: LocalizedStringResource = "小组件切换独立录音"
    public static var description = IntentDescription("在桌面小组件内一键开启或停止耳机内置存储独立录音。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedStore.loadState().isRecording
        _ = await BudsBLEManager.shared.sendOneShotCommand(
            .setRecording(!current),
            timeout: 5.0
        )
        return .result()
    }
}

public struct WidgetFindBudsIntent: AppIntent {
    public static var title: LocalizedStringResource = "查找耳机响铃"
    public static var description = IntentDescription("切换左耳、右耳或双耳查找响铃状态。")
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "目标")
    public var target: FindBudsTargetAppEnum

    public init() {
        self.target = .both
    }

    public init(target: FindBudsTargetAppEnum) {
        self.target = target
    }

    public func perform() async throws -> some IntentResult {
        let state = SharedStore.loadState()
        let isCurrentlyRinging: Bool
        switch target {
        case .both: isCurrentlyRinging = state.isRingingBoth
        case .left: isCurrentlyRinging = state.ringingLeft
        case .right: isCurrentlyRinging = state.ringingRight
        }
        _ = await BudsBLEManager.shared.sendOneShotCommand(
            .setFindBuds(target: target.target, ringing: !isCurrentlyRinging),
            timeout: 5.0
        )
        return .result()
    }
}

// MARK: - 控制中心专用单意互斥高亮开关（最多亮 1 颗，全灭=关闭，零歧义）

public struct SetDeepANCControlIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "深度降噪开关"
    public static var description = IntentDescription("开启切至深度降噪，再次点击关闭降噪。")

    @Parameter(title: "已开启")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        let action: BudsCommandAction = value ? .setANCWithLevel(.deep) : .setANC(.off)
        _ = await BudsBLEManager.shared.sendOneShotCommand(action, timeout: 5.0)
        return .result()
    }
}

public struct SetLightANCControlIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "轻度降噪开关"
    public static var description = IntentDescription("开启切至轻度降噪，再次点击关闭降噪。")

    @Parameter(title: "已开启")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        let action: BudsCommandAction = value ? .setANCWithLevel(.light) : .setANC(.off)
        _ = await BudsBLEManager.shared.sendOneShotCommand(action, timeout: 5.0)
        return .result()
    }
}

public struct SetAmbientTransControlIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "环境通透开关"
    public static var description = IntentDescription("开启切至环境增强通透，再次点击关闭。")

    @Parameter(title: "已开启")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        let action: BudsCommandAction = value ? .setTransparencyWithSubMode(.ambientEnhance) : .setANC(.off)
        _ = await BudsBLEManager.shared.sendOneShotCommand(action, timeout: 5.0)
        return .result()
    }
}

public struct SetVoiceTransControlIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "人声通透开关"
    public static var description = IntentDescription("开启切至人声增强通透，再次点击关闭。")

    @Parameter(title: "已开启")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        let action: BudsCommandAction = value ? .setTransparencyWithSubMode(.voiceEnhance) : .setANC(.off)
        _ = await BudsBLEManager.shared.sendOneShotCommand(action, timeout: 5.0)
        return .result()
    }
}

public struct SetRecordingIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "耳机独立录音"
    public static var description = IntentDescription("开启或停止小米耳机内置存储独立录音。")

    @Parameter(title: "正在录音")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setRecording(value), timeout: 5.0)
        return .result()
    }
}

public struct SetFindBothIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "查找两侧耳机"
    public static var description = IntentDescription("开启或停止双耳查找响铃。")

    @Parameter(title: "响铃中")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setFindBuds(target: .both, ringing: value), timeout: 5.0)
        return .result()
    }
}

public struct SetFindLeftIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "查找左耳"
    public static var description = IntentDescription("开启或停止仅左耳查找响铃。")

    @Parameter(title: "响铃中")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setFindBuds(target: .left, ringing: value), timeout: 5.0)
        return .result()
    }
}

public struct SetFindRightIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "查找右耳"
    public static var description = IntentDescription("开启或停止仅右耳查找响铃。")

    @Parameter(title: "响铃中")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setFindBuds(target: .right, ringing: value), timeout: 5.0)
        return .result()
    }
}

public struct SetSpatialControlIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "沉浸声开关"
    public static var description = IntentDescription("开启或关闭 Xiaomi Buds 5 Pro Wi-Fi 空间沉浸声。")

    @Parameter(title: "开启沉浸声")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setSpatial(value), timeout: 5.0)
        return .result()
    }
}

public struct SetHarmanMasterControlIntent: SetValueIntent {
    public static var title: LocalizedStringResource = "哈曼大师调音"
    public static var description = IntentDescription("开启切至哈曼大师，关闭切至 Harman AudioEFX。")

    @Parameter(title: "哈曼大师")
    public var value: Bool

    public init() {}

    public func perform() async throws -> some IntentResult {
        let eq: EQMode = value ? .harmanMaster : .audioEFX
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setEQ(eq), timeout: 5.0)
        return .result()
    }
}

public struct StartLiveActivityIntent: AppIntent {
    public static var title: LocalizedStringResource = "在灵动岛显示耳机状态"
    public static var description = IntentDescription("适合配合快捷指令自动化：蓝牙连上 Buds 5 Pro 时弹出灵动岛。")
    public static var openAppWhenRun: Bool = true

    public init() {}

    public func perform() async throws -> some IntentResult {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            return .result()
        }
        let state = BudsBLEManager.shared.state
        let contentState = BudsActivityAttributes.ContentState(from: state)
        if let existing = Activity<BudsActivityAttributes>.activities.first {
            await existing.update(ActivityContent(state: contentState, staleDate: nil))
        } else {
            let attributes = BudsActivityAttributes(deviceName: state.deviceName)
            _ = try? Activity<BudsActivityAttributes>.request(
                attributes: attributes,
                content: ActivityContent(state: contentState, staleDate: nil),
                pushType: nil
            )
        }
        await MainActor.run {
            if BudsBLEManager.shared.bluetoothState == .poweredOn {
                BudsBLEManager.shared.startDiscoveryAndConnect()
            }
        }
        return .result()
    }
}

public struct BudsShortcutsProvider: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CycleANCIntent(),
            phrases: [
                "用 \(.applicationName) 切换降噪",
                "切换耳机聆听模式 \(.applicationName)"
            ],
            shortTitle: "切换降噪",
            systemImageName: "ear.badge.waveform"
        )
        AppShortcut(
            intent: ToggleSpatialIntent(),
            phrases: [
                "用 \(.applicationName) 切换沉浸声"
            ],
            shortTitle: "切换沉浸声",
            systemImageName: "spatial.capture.fill"
        )
        AppShortcut(
            intent: StartLiveActivityIntent(),
            phrases: [
                "在灵动岛显示 \(.applicationName)"
            ],
            shortTitle: "弹出灵动岛",
            systemImageName: "capsule.fill"
        )
    }
}
