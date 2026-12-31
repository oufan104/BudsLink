import Foundation
import CoreBluetooth

public enum BudsProtocol {
    // Verified GATT Service & Characteristics on iOS CoreBluetooth
    public static let serviceAF00 = CBUUID(string: "AF00")
    public static let charAF07Write = CBUUID(string: "AF07")   // Write Without Response
    public static let charAF08Notify = CBUUID(string: "AF08")  // Notify
    public static let serviceFD2D = CBUUID(string: "FD2D")     // Broadcast + fallback service
    public static let xiaomiCompanyID: UInt16 = 0x038F

    // Frame markers: FE DC BA [Flag] [Opcode] [LenHi] [LenLo] [Params...] EF
    public static let header: [UInt8] = [0xFE, 0xDC, 0xBA]
    public static let trailer: UInt8 = 0xEF

    public static func buildFrame(flag: UInt8 = 0xC4, opcode: UInt8, sn: UInt8, payload: [UInt8]) -> Data {
        let params: [UInt8] = [sn] + payload
        let lenHi = UInt8((params.count >> 8) & 0xFF)
        let lenLo = UInt8(params.count & 0xFF)
        let bytes = header + [flag, opcode, lenHi, lenLo] + params + [trailer]
        return Data(bytes)
    }

    public static func buildAck(opcode: UInt8, sn: UInt8) -> Data {
        let bytes: [UInt8] = header + [0x04, opcode, 0x00, 0x02, 0x00, sn, trailer]
        return Data(bytes)
    }

    // Verified Commands
    public static func cmdQueryInfo(sn: UInt8) -> Data {
        buildFrame(opcode: 0x02, sn: sn, payload: [0xFF, 0xFF, 0xFF, 0xFF])
    }

    public static func cmdSetANC(_ mode: ANCMode, sn: UInt8) -> Data {
        buildFrame(opcode: 0x08, sn: sn, payload: [0x02, 0x04, mode.rawValue])
    }

    public static func cmdSetANCSubMode(_ level: ANCLevel, sn: UInt8) -> Data {
        buildFrame(opcode: 0xF2, sn: sn, payload: [0x04, 0x00, 0x0B, 0x01, level.rawValue])
    }

    public static func cmdSetTransparencySubMode(_ sub: TransparencySubMode, sn: UInt8) -> Data {
        buildFrame(opcode: 0xF2, sn: sn, payload: [0x04, 0x00, 0x0B, 0x02, sub.rawValue])
    }

    public static func cmdSetAdaptiveANC(_ enabled: Bool, sn: UInt8) -> Data {
        buildFrame(opcode: 0xF2, sn: sn, payload: [0x03, 0x00, 0x25, enabled ? 0x01 : 0x00])
    }

    public static func cmdSetRecording(_ start: Bool, sn: UInt8) -> Data {
        buildFrame(opcode: 0xF2, sn: sn, payload: [0x05, 0x00, 0x4B, start ? 0x01 : 0x02, 0xFF, 0x00])
    }

    public static func cmdSetFindBuds(target: FindBudsTarget, ringing: Bool, sn: UInt8) -> Data {
        buildFrame(opcode: 0xF2, sn: sn, payload: [0x04, 0x00, 0x09, ringing ? 0x01 : 0x00, target.rawValue])
    }

    public static func cmdSetEQ(_ mode: EQMode, sn: UInt8) -> Data {
        buildFrame(opcode: 0xF2, sn: sn, payload: [0x03, 0x00, 0x07, mode.rawValue])
    }

    public static func cmdSetSpatial(_ enabled: Bool, sn: UInt8) -> Data {
        buildFrame(opcode: 0xF2, sn: sn, payload: [0x03, 0x00, 0x1D, enabled ? 0x03 : 0x02])
    }

    public static func cmdQueryAudioState(sn: UInt8) -> Data {
        // Query Prop 0x07 (EQ), 0x1E (Spatial), 0x0B (ANC/Trans submode), 0x25 (Adaptive ANC), 0x44 (Recording)
        buildFrame(opcode: 0xF3, sn: sn, payload: [0x00, 0x07, 0x00, 0x1E, 0x00, 0x0B, 0x00, 0x25, 0x00, 0x44])
    }

    // MARK: - Advertisement Battery Decoder
    public struct BatteryReading: Sendable {
        public var left: Int?
        public var right: Int?
        public var caseLevel: Int?
        public var leftCharging: Bool = false
        public var rightCharging: Bool = false
        public var caseCharging: Bool = false
    }

    public static func decodeBatteryByte(_ byte: UInt8) -> (level: Int?, charging: Bool) {
        if byte == 0xFF || byte == 0x7F {
            return (nil, false)
        }
        let charging = (byte & 0x80) != 0
        let level = Int(byte & 0x7F)
        guard level <= 100 else { return (nil, false) }
        return (level, charging)
    }

    public static func parseAdvertisement(serviceData: Data?, manufacturerData: Data?) -> BatteryReading? {
        // Verified <FD2D> broadcast from Xiaomi Buds 5 Pro Wi-Fi:
        // [0..11] header/id, [12] Left, [13] Right, [14] Case, ...
        if let sd = serviceData, sd.count >= 15 {
            let b = [UInt8](sd)
            let l = decodeBatteryByte(b[12])
            let r = decodeBatteryByte(b[13])
            let c = decodeBatteryByte(b[14])
            if l.level != nil || r.level != nil || c.level != nil {
                return BatteryReading(
                    left: l.level, right: r.level, caseLevel: c.level,
                    leftCharging: l.charging, rightCharging: r.charging, caseCharging: c.charging
                )
            }
        }
        return nil
    }

    public static func isXiaomiBudsManufacturerData(_ data: Data?) -> Bool {
        guard let data = data, data.count >= 2 else { return false }
        let b = [UInt8](data)
        let cid = UInt16(b[0]) | (UInt16(b[1]) << 8)
        return cid == xiaomiCompanyID
    }

    // MARK: - Frame Parser
    public struct ParsedFrame: Sendable {
        public var flag: UInt8
        public var opcode: UInt8
        public var isCommand: Bool
        public var sn: UInt8
        public var status: UInt8
        public var body: [UInt8]
    }

    public static func parseFrames(from data: Data) -> [ParsedFrame] {
        let bytes = [UInt8](data)
        var frames: [ParsedFrame] = []
        var i = 0
        while i + 8 <= bytes.count {
            if bytes[i] == 0xFE && bytes[i + 1] == 0xDC && bytes[i + 2] == 0xBA {
                let flag = bytes[i + 3]
                let opcode = bytes[i + 4]
                let plen = (Int(bytes[i + 5]) << 8) | Int(bytes[i + 6])
                let end = i + 7 + plen
                if end < bytes.count && bytes[end] == 0xEF {
                    let params = Array(bytes[(i + 7)..<end])
                    let isCmd = (flag & 0x80) != 0
                    if isCmd, let sn = params.first {
                        frames.append(ParsedFrame(
                            flag: flag, opcode: opcode, isCommand: true,
                            sn: sn, status: 0, body: Array(params.dropFirst())
                        ))
                    } else if !isCmd, params.count >= 2 {
                        frames.append(ParsedFrame(
                            flag: flag, opcode: opcode, isCommand: false,
                            sn: params[1], status: params[0], body: Array(params.dropFirst(2))
                        ))
                    }
                    i = end + 1
                    continue
                }
            }
            i += 1
        }
        return frames
    }

    public static func parseTLVs(_ bytes: [UInt8]) -> [(type: UInt8, value: [UInt8])] {
        var result: [(UInt8, [UInt8])] = []
        var idx = 0
        while idx + 2 <= bytes.count {
            let len = Int(bytes[idx])
            if len == 0 || idx + 1 + len > bytes.count { break }
            let type = bytes[idx + 1]
            let val = Array(bytes[(idx + 2)..<(idx + 1 + len)])
            result.append((type, val))
            idx += 1 + len
        }
        return result
    }

    public static func applyFrame(_ frame: ParsedFrame, to state: inout BudsState) {
        switch frame.opcode {
        case 0x02: // Device info response
            for (t, v) in parseTLVs(frame.body) {
                if t == 0x00, let name = String(bytes: v, encoding: .utf8), !name.isEmpty {
                    state.deviceName = name
                } else if t == 0x04, let ancVal = v.first, let mode = ANCMode(rawValue: ancVal) {
                    state.ancMode = mode
                } else if t == 0x07, v.count >= 3 {
                    let l = decodeBatteryByte(v[0])
                    let r = decodeBatteryByte(v[1])
                    let c = decodeBatteryByte(v[2])
                    state.leftBattery = l.level
                    state.rightBattery = r.level
                    state.caseBattery = c.level
                    state.leftCharging = l.charging
                    state.rightCharging = r.charging
                    state.caseCharging = c.charging
                }
            }

        case 0x0E: // Active status push (battery + ANC)
            for (t, v) in parseTLVs(frame.body) {
                if t == 0x00, v.count >= 3 {
                    let l = decodeBatteryByte(v[0])
                    let r = decodeBatteryByte(v[1])
                    let c = decodeBatteryByte(v[2])
                    state.leftBattery = l.level
                    state.rightBattery = r.level
                    state.caseBattery = c.level
                    state.leftCharging = l.charging
                    state.rightCharging = r.charging
                    state.caseCharging = c.charging
                } else if t == 0x04, let ancVal = v.first, let mode = ANCMode(rawValue: ancVal) {
                    state.ancMode = mode
                }
            }

        case 0xF3, 0xF4: // Property read response / push
            for (t, v) in parseTLVs(frame.body) where t == 0x00 && v.count >= 2 {
                let propID = v[0]
                let propVal = v[1]
                switch propID {
                case 0x07:
                    if let eq = EQMode(rawValue: propVal) {
                        state.eqMode = eq
                    }
                case 0x1E:
                    state.spatialAudio = (propVal == 0x03)
                case 0x0B:
                    if let mode = ANCMode(rawValue: propVal) {
                        state.ancMode = mode
                        if v.count >= 3 {
                            if mode == .anc {
                                state.ancLevel = ANCLevel.from(raw: v[2])
                            } else if mode == .transparency, let sub = TransparencySubMode(rawValue: v[2]) {
                                state.transparencySubMode = sub
                            }
                        }
                    }
                case 0x25:
                    state.adaptiveANC = (propVal == 0x01)
                case 0x44:
                    if v.count >= 3 {
                        state.isRecording = (v[2] == 0x02)
                    }
                case 0x09:
                    if v.count >= 3 {
                        let ringing = (v[1] == 0x01)
                        switch v[2] {
                        case 0x01:
                            state.ringingLeft = ringing
                        case 0x02:
                            state.ringingRight = ringing
                        case 0x03:
                            state.ringingLeft = ringing
                            state.ringingRight = ringing
                        default:
                            break
                        }
                    }
                default:
                    break
                }
            }

        default:
            break
        }
        state.lastUpdated = Date()
    }

    public static func hexString(_ data: Data) -> String {
        data.map { String(format: "%02X", $0) }.joined()
    }
}
