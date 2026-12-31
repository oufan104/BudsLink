import Foundation
import ActivityKit

public enum ANCMode: UInt8, Codable, CaseIterable, Sendable {
    case off = 0x00
    case anc = 0x01
    case transparency = 0x02

    public var label: String {
        switch self {
        case .anc: return "降噪"
        case .transparency: return "通透"
        case .off: return "关闭"
        }
    }

    public var shortLabel: String {
        switch self {
        case .anc: return "降噪"
        case .transparency: return "通透"
        case .off: return "关闭"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .anc: return "ear.badge.waveform"
        case .transparency: return "waveform.badge.mic"
        case .off: return "ear.trianglebadge.exclamationmark"
        }
    }

    public var next: ANCMode {
        switch self {
        case .anc: return .transparency
        case .transparency: return .off
        case .off: return .anc
        }
    }
}

public enum EQMode: UInt8, Codable, CaseIterable, Sendable {
    case audioEFX = 0x0E
    case harmanMaster = 0x0F

    public var label: String {
        switch self {
        case .audioEFX: return "AudioEFX"
        case .harmanMaster: return "哈曼大师"
        }
    }

    public var fullLabel: String {
        switch self {
        case .audioEFX: return "Harman AudioEFX"
        case .harmanMaster: return "Harman Master"
        }
    }

    public var subtitle: String {
        switch self {
        case .audioEFX: return "哈曼官方调音"
        case .harmanMaster: return "澎湃大师调音"
        }
    }

    public var toggled: EQMode {
        self == .audioEFX ? .harmanMaster : .audioEFX
    }
}

public enum BudsCommandAction: Sendable {
    case setANC(ANCMode)
    case setEQ(EQMode)
    case setSpatial(Bool)
    case queryStatus
}

public struct BudsState: Codable, Equatable, Sendable {
    public var leftBattery: Int?
    public var rightBattery: Int?
    public var caseBattery: Int?
    public var leftCharging: Bool
    public var rightCharging: Bool
    public var caseCharging: Bool
    public var ancMode: ANCMode
    public var eqMode: EQMode
    public var spatialAudio: Bool
    public var isConnected: Bool
    public var connectionSource: String
    public var deviceName: String
    public var lastUpdated: Date
    public var peripheralUUID: String?

    public static let initial = BudsState(
        leftBattery: nil,
        rightBattery: nil,
        caseBattery: nil,
        leftCharging: false,
        rightCharging: false,
        caseCharging: false,
        ancMode: .anc,
        eqMode: .audioEFX,
        spatialAudio: false,
        isConnected: false,
        connectionSource: "等待连接",
        deviceName: "Xiaomi Buds 5 Pro Wi-Fi",
        lastUpdated: Date(timeIntervalSince1970: 0),
        peripheralUUID: nil
    )

    public var statusSummary: String {
        "\(ancMode.label) · \(eqMode.label) · 沉浸声\(spatialAudio ? "开" : "关")"
    }

    public var compactBatteryText: String {
        if let l = leftBattery, let r = rightBattery {
            return "\(min(l, r))%"
        }
        if let l = leftBattery { return "\(l)%" }
        if let r = rightBattery { return "\(r)%" }
        return "--"
    }

    public var lrBatteryText: String {
        let l = leftBattery.map { "\($0)%" } ?? "--"
        let r = rightBattery.map { "\($0)%" } ?? "--"
        return "L \(l) · R \(r)"
    }
}

public struct BudsActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var leftBattery: Int?
        public var rightBattery: Int?
        public var caseBattery: Int?
        public var ancRaw: UInt8
        public var eqRaw: UInt8
        public var spatialAudio: Bool
        public var isConnected: Bool

        public init(from state: BudsState) {
            self.leftBattery = state.leftBattery
            self.rightBattery = state.rightBattery
            self.caseBattery = state.caseBattery
            self.ancRaw = state.ancMode.rawValue
            self.eqRaw = state.eqMode.rawValue
            self.spatialAudio = state.spatialAudio
            self.isConnected = state.isConnected
        }

        public var ancMode: ANCMode {
            ANCMode(rawValue: ancRaw) ?? .off
        }

        public var eqMode: EQMode {
            EQMode(rawValue: eqRaw) ?? .audioEFX
        }

        public var compactBattery: String {
            if let l = leftBattery, let r = rightBattery {
                return "\(min(l, r))%"
            }
            if let l = leftBattery { return "\(l)%" }
            if let r = rightBattery { return "\(r)%" }
            return "--"
        }

        public var statusLine: String {
            "\(ancMode.label) · \(eqMode.label) · 沉浸声\(spatialAudio ? "开" : "关")"
        }
    }

    public var deviceName: String

    public init(deviceName: String = "Xiaomi Buds 5 Pro Wi-Fi") {
        self.deviceName = deviceName
    }
}
