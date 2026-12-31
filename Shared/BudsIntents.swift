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

// MARK: - 双进程均可直接执行 CoreBluetooth 发包（无论主 App 后台还是 Widget Extension 进程）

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
