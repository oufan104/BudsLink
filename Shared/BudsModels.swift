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

public enum TransparencySubMode: UInt8, Codable, CaseIterable, Sendable {
    case standard = 0x00
    case voiceEnhance = 0x01
    case ambientEnhance = 0x02

    public var label: String {
        switch self {
        case .standard: return "标准通透"
        case .voiceEnhance: return "人声增强"
        case .ambientEnhance: return "环境增强"
        }
    }

    public var shortLabel: String {
        switch self {
        case .standard: return "标准"
        case .voiceEnhance: return "人声增强"
        case .ambientEnhance: return "环境增强"
        }
    }

    public var toggledEnhance: TransparencySubMode {
        self == .voiceEnhance ? .ambientEnhance : .voiceEnhance
    }
}

public enum ANCLevel: UInt8, Codable, CaseIterable, Sendable {
    case light = 0x01
    case balanced = 0x0A
    case deep = 0x13

    public var label: String {
        switch self {
        case .light: return "轻度降噪"
        case .balanced: return "均衡降噪"
        case .deep: return "深度降噪"
        }
    }

    public var shortLabel: String {
        switch self {
        case .light: return "轻度"
        case .balanced: return "均衡"
        case .deep: return "深度"
        }
    }

    public var toggledLightDeep: ANCLevel {
        self == .deep ? .light : .deep
    }

    public static func from(raw: UInt8) -> ANCLevel {
        if raw <= 0x05 { return .light }
        if raw <= 0x0E { return .balanced }
        return .deep
    }
}

public enum FindBudsTarget: UInt8, Codable, CaseIterable, Sendable {
    case left = 0x01
    case right = 0x02
    case both = 0x03

    public var label: String {
        switch self {
        case .left: return "仅左侧"
        case .right: return "仅右侧"
        case .both: return "两侧耳机"
        }
    }

    public var shortLabel: String {
        switch self {
        case .left: return "左耳"
        case .right: return "右耳"
        case .both: return "双耳"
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
    case setANCWithLevel(ANCLevel)
    case setTransparencyWithSubMode(TransparencySubMode)
    case setAdaptiveANC(Bool)
    case setRecording(Bool)
    case setFindBuds(target: FindBudsTarget, ringing: Bool)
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
    public var transparencySubMode: TransparencySubMode
    public var ancLevel: ANCLevel
    public var adaptiveANC: Bool
    public var isRecording: Bool
    public var ringingLeft: Bool
    public var ringingRight: Bool
    public var eqMode: EQMode
    public var spatialAudio: Bool
    public var isConnected: Bool
    public var connectionSource: String
    public var deviceName: String
    public var lastUpdated: Date
    public var peripheralUUID: String?

    public init(
        leftBattery: Int?,
        rightBattery: Int?,
        caseBattery: Int?,
        leftCharging: Bool,
        rightCharging: Bool,
        caseCharging: Bool,
        ancMode: ANCMode,
        transparencySubMode: TransparencySubMode = .ambientEnhance,
        ancLevel: ANCLevel = .deep,
        adaptiveANC: Bool = false,
        isRecording: Bool = false,
        ringingLeft: Bool = false,
        ringingRight: Bool = false,
        eqMode: EQMode,
        spatialAudio: Bool,
        isConnected: Bool,
        connectionSource: String,
        deviceName: String,
        lastUpdated: Date,
        peripheralUUID: String?
    ) {
        self.leftBattery = leftBattery
        self.rightBattery = rightBattery
        self.caseBattery = caseBattery
        self.leftCharging = leftCharging
        self.rightCharging = rightCharging
        self.caseCharging = caseCharging
        self.ancMode = ancMode
        self.transparencySubMode = transparencySubMode
        self.ancLevel = ancLevel
        self.adaptiveANC = adaptiveANC
        self.isRecording = isRecording
        self.ringingLeft = ringingLeft
        self.ringingRight = ringingRight
        self.eqMode = eqMode
        self.spatialAudio = spatialAudio
        self.isConnected = isConnected
        self.connectionSource = connectionSource
        self.deviceName = deviceName
        self.lastUpdated = lastUpdated
        self.peripheralUUID = peripheralUUID
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.leftBattery = try c.decodeIfPresent(Int.self, forKey: .leftBattery)
        self.rightBattery = try c.decodeIfPresent(Int.self, forKey: .rightBattery)
        self.caseBattery = try c.decodeIfPresent(Int.self, forKey: .caseBattery)
        self.leftCharging = try c.decodeIfPresent(Bool.self, forKey: .leftCharging) ?? false
        self.rightCharging = try c.decodeIfPresent(Bool.self, forKey: .rightCharging) ?? false
        self.caseCharging = try c.decodeIfPresent(Bool.self, forKey: .caseCharging) ?? false
        self.ancMode = try c.decodeIfPresent(ANCMode.self, forKey: .ancMode) ?? .anc
        self.transparencySubMode = try c.decodeIfPresent(TransparencySubMode.self, forKey: .transparencySubMode) ?? .ambientEnhance
        self.ancLevel = try c.decodeIfPresent(ANCLevel.self, forKey: .ancLevel) ?? .deep
        self.adaptiveANC = try c.decodeIfPresent(Bool.self, forKey: .adaptiveANC) ?? false
        self.isRecording = try c.decodeIfPresent(Bool.self, forKey: .isRecording) ?? false
        self.ringingLeft = try c.decodeIfPresent(Bool.self, forKey: .ringingLeft) ?? false
        self.ringingRight = try c.decodeIfPresent(Bool.self, forKey: .ringingRight) ?? false
        self.eqMode = try c.decodeIfPresent(EQMode.self, forKey: .eqMode) ?? .audioEFX
        self.spatialAudio = try c.decodeIfPresent(Bool.self, forKey: .spatialAudio) ?? false
        self.isConnected = try c.decodeIfPresent(Bool.self, forKey: .isConnected) ?? false
        self.connectionSource = try c.decodeIfPresent(String.self, forKey: .connectionSource) ?? "等待连接"
        self.deviceName = try c.decodeIfPresent(String.self, forKey: .deviceName) ?? "Xiaomi Buds 5 Pro Wi-Fi"
        self.lastUpdated = try c.decodeIfPresent(Date.self, forKey: .lastUpdated) ?? Date(timeIntervalSince1970: 0)
        self.peripheralUUID = try c.decodeIfPresent(String.self, forKey: .peripheralUUID)
    }

    public static let initial = BudsState(
        leftBattery: nil,
        rightBattery: nil,
        caseBattery: nil,
        leftCharging: false,
        rightCharging: false,
        caseCharging: false,
        ancMode: .anc,
        transparencySubMode: .ambientEnhance,
        ancLevel: .deep,
        adaptiveANC: false,
        isRecording: false,
        ringingLeft: false,
        ringingRight: false,
        eqMode: .audioEFX,
        spatialAudio: false,
        isConnected: false,
        connectionSource: "等待连接",
        deviceName: "Xiaomi Buds 5 Pro Wi-Fi",
        lastUpdated: Date(timeIntervalSince1970: 0),
        peripheralUUID: nil
    )

    public var isRingingBoth: Bool { ringingLeft && ringingRight }
    public var isRingingAny: Bool { ringingLeft || ringingRight }

    public var listeningDetailLabel: String {
        switch ancMode {
        case .anc:
            return adaptiveANC ? "自适应降噪" : ancLevel.label
        case .transparency:
            return transparencySubMode.label
        case .off:
            return "关闭"
        }
    }

    public var statusSummary: String {
        "\(listeningDetailLabel) · \(eqMode.label)\(isRecording ? " · 录音中" : "")"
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
