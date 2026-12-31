import Foundation
import AppIntents
import WidgetKit
import ActivityKit

public enum ANCModeAppEnum: String, AppEnum {
    case anc
    case transparency
    case off

    public static var typeDisplayRepresentation: TypeDisplayRepresentation = "降噪模式"
    public static var caseDisplayRepresentations: [ANCModeAppEnum: DisplayRepresentation] = [
        .anc: "降噪",
        .transparency: "通透",
        .off: "关闭"
    ]

    public var mode: ANCMode {
        switch self {
        case .anc: return .anc
        case .transparency: return .transparency
        case .off: return .off
        }
    }
}

public struct SetANCIntent: AppIntent {
    public static var title: LocalizedStringResource = "设置耳机降噪模式"
    public static var description = IntentDescription("切换 Xiaomi Buds 5 Pro Wi-Fi 的降噪、通透或关闭模式。")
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
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setANC(mode.mode))
        return .result()
    }
}

public struct CycleANCIntent: AppIntent {
    public static var title: LocalizedStringResource = "循环切换降噪模式"
    public static var description = IntentDescription("在降噪、通透与关闭之间一键循环切换。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedStore.loadState().ancMode
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setANC(current.next))
        return .result()
    }
}

public struct ToggleTransparencyIntent: AppIntent {
    public static var title: LocalizedStringResource = "切换通透模式"
    public static var description = IntentDescription("在通透模式与降噪模式之间一键切换。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedStore.loadState().ancMode
        let target: ANCMode = (current == .transparency) ? .anc : .transparency
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setANC(target))
        return .result()
    }
}

public struct ToggleEQIntent: AppIntent {
    public static var title: LocalizedStringResource = "切换哈曼音效"
    public static var description = IntentDescription("在 Harman AudioEFX 与哈曼大师调音之间切换。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedStore.loadState().eqMode
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setEQ(current.toggled))
        return .result()
    }
}

public struct ToggleSpatialIntent: AppIntent {
    public static var title: LocalizedStringResource = "切换沉浸声"
    public static var description = IntentDescription("开启或关闭 Xiaomi Buds 5 Pro Wi-Fi 空间沉浸声。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedStore.loadState().spatialAudio
        _ = await BudsBLEManager.shared.sendOneShotCommand(.setSpatial(!current))
        return .result()
    }
}

public struct StartLiveActivityIntent: AppIntent {
    public static var title: LocalizedStringResource = "在灵动岛显示耳机状态"
    public static var description = IntentDescription("适合配合快捷指令自动化：蓝牙连上 Buds 5 Pro 时自动弹出灵动岛。")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            return .result()
        }
        let state = SharedStore.loadState()
        let contentState = BudsActivityAttributes.ContentState(from: state)
        if let existing = Activity<BudsActivityAttributes>.activities.first {
            await existing.update(ActivityContent(state: contentState, staleDate: nil))
        } else {
            let attrs = BudsActivityAttributes(deviceName: state.deviceName)
            _ = try? Activity<BudsActivityAttributes>.request(
                attributes: attrs,
                content: ActivityContent(state: contentState, staleDate: nil),
                pushType: nil
            )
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
                "切换耳机降噪模式 \(.applicationName)"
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
