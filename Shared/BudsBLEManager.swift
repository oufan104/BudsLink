import Foundation
import CoreBluetooth
import Combine
import WidgetKit
import ActivityKit

public struct BLELogEntry: Identifiable, Sendable {
    public let id = UUID()
    public let time: String
    public let direction: String
    public let message: String
}

public final class BudsBLEManager: NSObject, ObservableObject {
    public static let shared = BudsBLEManager()

    @Published public private(set) var state: BudsState
    @Published public private(set) var bluetoothState: CBManagerState = .unknown
    @Published public private(set) var logs: [BLELogEntry] = []

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var notifyChar: CBCharacteristic?
    private var snCounter: UInt8 = 1
    private var pendingOneShot: [UUID: (action: BudsCommandAction, continuation: CheckedContinuation<Bool, Never>)] = [:]
    private var syncWorkItem: DispatchWorkItem?

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    override private init() {
        self.state = SharedStore.loadState()
        super.init()
        self.central = CBCentralManager(delegate: self, queue: .main)
    }

    private func nextSN() -> UInt8 {
        let current = snCounter
        snCounter = snCounter == 255 ? 1 : snCounter &+ 1
        return current
    }

    private func appendLog(_ direction: String, _ message: String) {
        let entry = BLELogEntry(
            time: Self.timeFormatter.string(from: Date()),
            direction: direction,
            message: message
        )
        logs.insert(entry, at: 0)
        if logs.count > 30 {
            logs.removeLast(logs.count - 30)
        }
    }

    private func commitState(reloadWidgets: Bool = true) {
        SharedStore.saveState(state)
        if reloadWidgets {
            WidgetCenter.shared.reloadAllTimelines()
            ControlCenter.shared.reloadAllControls()
        }
        syncLiveActivities()
    }

    private func commitStateDebounced() {
        syncWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.commitState(reloadWidgets: true)
        }
        syncWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }

    private func syncLiveActivities() {
        let contentState = BudsActivityAttributes.ContentState(from: state)
        for activity in Activity<BudsActivityAttributes>.activities {
            Task {
                await activity.update(ActivityContent(state: contentState, staleDate: nil))
            }
        }
    }

    public func syncLiveActivitiesAsync() async {
        let contentState = BudsActivityAttributes.ContentState(from: state)
        for activity in Activity<BudsActivityAttributes>.activities {
            await activity.update(ActivityContent(state: contentState, staleDate: nil))
        }
    }

    public func startDiscoveryAndConnect() {
        guard central.state == .poweredOn else { return }

        // 1. Try already-connected peripherals exposing AF00 or FD2D
        let connected = central.retrieveConnectedPeripherals(withServices: [
            BudsProtocol.serviceAF00,
            BudsProtocol.serviceFD2D
        ])
        if let target = connected.first {
            appendLog("SYS", "发现已连接外设: \(target.name ?? target.identifier.uuidString.prefix(8).description)")
            connect(to: target)
        } else if let savedUUID = SharedStore.savedPeripheralUUID() {
            // 2. Try previously paired UUID
            let known = central.retrievePeripherals(withIdentifiers: [savedUUID])
            if let target = known.first {
                appendLog("SYS", "尝试重连缓存外设")
                connect(to: target)
            }
        }

        // 3. Always scan to receive FD2D broadcast battery updates and catch nearby buds
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
        if !state.isConnected {
            state.connectionSource = "扫描中"
        }
    }

    public func forceReconnect() {
        guard central.state == .poweredOn else { return }
        if let p = peripheral {
            central.cancelPeripheralConnection(p)
        }
        peripheral = nil
        writeChar = nil
        notifyChar = nil
        state.isConnected = false
        state.connectionSource = "重连中"
        startDiscoveryAndConnect()
    }

    private func connect(to target: CBPeripheral) {
        peripheral = target
        target.delegate = self
        SharedStore.savePeripheralUUID(target.identifier)
        state.peripheralUUID = target.identifier.uuidString
        central.connect(target, options: nil)
    }

    public func send(_ action: BudsCommandAction) {
        guard let p = peripheral, let w = writeChar else {
            appendLog("ERR", "AF07 尚未就绪")
            return
        }
        let sn = nextSN()
        let frame: Data
        switch action {
        case .queryStatus:
            frame = BudsProtocol.cmdQueryInfo(sn: sn)
        case .setANC(let mode):
            frame = BudsProtocol.cmdSetANC(mode, sn: sn)
            state.ancMode = mode
        case .setANCWithLevel(let level):
            frame = BudsProtocol.cmdSetANC(.anc, sn: sn)
            state.ancMode = .anc
            state.ancLevel = level
            state.adaptiveANC = false
            let subFrame = BudsProtocol.cmdSetANCSubMode(level, sn: nextSN())
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                guard let self, let p = self.peripheral, let w = self.writeChar else { return }
                p.writeValue(subFrame, for: w, type: .withoutResponse)
                self.appendLog("TX", BudsProtocol.hexString(subFrame))
            }
        case .setTransparencyWithSubMode(let sub):
            frame = BudsProtocol.cmdSetANC(.transparency, sn: sn)
            state.ancMode = .transparency
            state.transparencySubMode = sub
            let subFrame = BudsProtocol.cmdSetTransparencySubMode(sub, sn: nextSN())
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                guard let self, let p = self.peripheral, let w = self.writeChar else { return }
                p.writeValue(subFrame, for: w, type: .withoutResponse)
                self.appendLog("TX", BudsProtocol.hexString(subFrame))
            }
        case .setAdaptiveANC(let enabled):
            if enabled && state.ancMode != .anc {
                frame = BudsProtocol.cmdSetANC(.anc, sn: sn)
                state.ancMode = .anc
                state.adaptiveANC = true
                let adaptiveFrame = BudsProtocol.cmdSetAdaptiveANC(true, sn: nextSN())
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                    guard let self, let p = self.peripheral, let w = self.writeChar else { return }
                    p.writeValue(adaptiveFrame, for: w, type: .withoutResponse)
                    self.appendLog("TX", BudsProtocol.hexString(adaptiveFrame))
                }
            } else {
                frame = BudsProtocol.cmdSetAdaptiveANC(enabled, sn: sn)
                state.adaptiveANC = enabled
            }
        case .setRecording(let start):
            frame = BudsProtocol.cmdSetRecording(start, sn: sn)
            state.isRecording = start
        case .setFindBuds(let target, let ringing):
            frame = BudsProtocol.cmdSetFindBuds(target: target, ringing: ringing, sn: sn)
            switch target {
            case .left:
                state.ringingLeft = ringing
            case .right:
                state.ringingRight = ringing
            case .both:
                state.ringingLeft = ringing
                state.ringingRight = ringing
            }
        case .setEQ(let mode):
            frame = BudsProtocol.cmdSetEQ(mode, sn: sn)
            state.eqMode = mode
        case .setSpatial(let enabled):
            frame = BudsProtocol.cmdSetSpatial(enabled, sn: sn)
            state.spatialAudio = enabled
        }
        p.writeValue(frame, for: w, type: .withoutResponse)
        appendLog("TX", BudsProtocol.hexString(frame))
        state.lastUpdated = Date()
        commitStateDebounced()

        if case .queryStatus = action {
            let audioQuery = BudsProtocol.cmdQueryAudioState(sn: nextSN())
            p.writeValue(audioQuery, for: w, type: .withoutResponse)
            appendLog("TX", BudsProtocol.hexString(audioQuery))
        }
    }

    // One-shot command helper for AppIntents (Control Center / Widgets / Action Button)
    public func sendOneShotCommand(_ action: BudsCommandAction, timeout: TimeInterval = 5.0) async -> Bool {
        // Optimistic shared state update first so UI responds instantly
        await MainActor.run {
            switch action {
            case .setANC(let m):
                state.ancMode = m
            case .setANCWithLevel(let level):
                state.ancMode = .anc
                state.ancLevel = level
                state.adaptiveANC = false
            case .setTransparencyWithSubMode(let sub):
                state.ancMode = .transparency
                state.transparencySubMode = sub
            case .setAdaptiveANC(let enabled):
                state.adaptiveANC = enabled
                if enabled { state.ancMode = .anc }
            case .setRecording(let start):
                state.isRecording = start
            case .setFindBuds(let target, let ringing):
                switch target {
                case .left: state.ringingLeft = ringing
                case .right: state.ringingRight = ringing
                case .both:
                    state.ringingLeft = ringing
                    state.ringingRight = ringing
                }
            case .setEQ(let e):
                state.eqMode = e
            case .setSpatial(let s):
                state.spatialAudio = s
            case .queryStatus:
                break
            }
            state.lastUpdated = Date()
            commitState(reloadWidgets: true)
        }

        if writeChar != nil, peripheral?.state == .connected {
            await MainActor.run {
                self.send(action)
            }
            await syncLiveActivitiesAsync()
            await MainActor.run {
                SharedStore.saveState(self.state)
                WidgetCenter.shared.reloadAllTimelines()
                ControlCenter.shared.reloadAllControls()
            }
            // 给 CoreBluetooth 留出 420ms 缓冲（覆盖 60ms 子档位第二包），避免后台 Intent 立即退出导致空中丢包
            try? await Task.sleep(nanoseconds: 420_000_000)
            return true
        }

        let sent = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            DispatchQueue.main.async {
                let id = UUID()
                self.pendingOneShot[id] = (action: action, continuation: continuation)
                if self.central.state == .poweredOn {
                    self.startDiscoveryAndConnect()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + timeout) {
                    if let pending = self.pendingOneShot.removeValue(forKey: id) {
                        pending.continuation.resume(returning: false)
                    }
                }
            }
        }
        await syncLiveActivitiesAsync()
        await MainActor.run {
            SharedStore.saveState(self.state)
            WidgetCenter.shared.reloadAllTimelines()
            ControlCenter.shared.reloadAllControls()
        }
        if sent {
            try? await Task.sleep(nanoseconds: 420_000_000)
        }
        return sent
    }

    private func flushPendingIfTimedOut() {
        let items = pendingOneShot
        pendingOneShot.removeAll()
        for (_, item) in items {
            item.continuation.resume(returning: false)
        }
    }

    private func flushPendingWithReadyCharacteristic() {
        let items = pendingOneShot
        pendingOneShot.removeAll()
        for (_, item) in items {
            send(item.action)
            item.continuation.resume(returning: true)
        }
    }
}

extension BudsBLEManager: CBCentralManagerDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        bluetoothState = central.state
        if central.state == .poweredOn {
            startDiscoveryAndConnect()
            if !pendingOneShot.isEmpty {
                appendLog("SYS", "蓝牙就绪，继续执行后台排队指令(\(pendingOneShot.count))")
            }
        } else if central.state == .poweredOff || central.state == .unauthorized || central.state == .unsupported {
            state.isConnected = false
            state.connectionSource = "蓝牙未开"
            flushPendingIfTimedOut()
        }
    }

    public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let advName = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
        let serviceDataDict = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data]
        let fd2dData = serviceDataDict?[BudsProtocol.serviceFD2D]
        let mfgData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data

        let looksLikeBuds =
            fd2dData != nil ||
            BudsProtocol.isXiaomiBudsManufacturerData(mfgData) ||
            advName.localizedCaseInsensitiveContains("Xiaomi Buds") ||
            peripheral.identifier == SharedStore.savedPeripheralUUID()

        guard looksLikeBuds else { return }

        // Parse zero-connection broadcast battery from <FD2D>
        if let reading = BudsProtocol.parseAdvertisement(serviceData: fd2dData, manufacturerData: mfgData) {
            var changed = false
            if state.leftBattery != reading.left { state.leftBattery = reading.left; changed = true }
            if state.rightBattery != reading.right { state.rightBattery = reading.right; changed = true }
            if state.caseBattery != reading.caseLevel { state.caseBattery = reading.caseLevel; changed = true }
            state.leftCharging = reading.leftCharging
            state.rightCharging = reading.rightCharging
            state.caseCharging = reading.caseCharging
            if !state.isConnected {
                state.connectionSource = "FD2D 广播"
            }
            if changed {
                state.lastUpdated = Date()
                commitState()
            }
        }

        if self.peripheral == nil || self.peripheral?.state == .disconnected {
            appendLog("SYS", "匹配耳机节点，发起连接")
            connect(to: peripheral)
        }
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        state.isConnected = true
        state.connectionSource = "AF00 已连"
        appendLog("SYS", "GATT 已连接，发现服务 AF00/FD2D")
        peripheral.discoverServices([BudsProtocol.serviceAF00, BudsProtocol.serviceFD2D])
        commitState()
    }

    public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        state.isConnected = false
        state.connectionSource = "已断开"
        writeChar = nil
        notifyChar = nil
        appendLog("SYS", "连接断开，准备自动重连")
        commitState()
        if central.state == .poweredOn {
            startDiscoveryAndConnect()
        }
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        state.isConnected = false
        state.connectionSource = "连接重试"
        flushPendingIfTimedOut()
    }
}

extension BudsBLEManager: CBPeripheralDelegate {
    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services where service.uuid == BudsProtocol.serviceAF00 {
            peripheral.discoverCharacteristics(
                [BudsProtocol.charAF07Write, BudsProtocol.charAF08Notify],
                for: service
            )
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let chars = service.characteristics else { return }
        for ch in chars {
            if ch.uuid == BudsProtocol.charAF07Write {
                writeChar = ch
                appendLog("SYS", "写入通道 AF07 就绪")
            } else if ch.uuid == BudsProtocol.charAF08Notify {
                notifyChar = ch
                peripheral.setNotifyValue(true, for: ch)
                appendLog("SYS", "已订阅 AF08 通知")
            }
        }
        if writeChar != nil && notifyChar != nil {
            state.connectionSource = "AF00 · 已连接"
            if !pendingOneShot.isEmpty {
                flushPendingWithReadyCharacteristic()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                    self?.send(.queryStatus)
                }
            } else {
                send(.queryStatus)
            }
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value, !data.isEmpty else { return }
        appendLog("RX", BudsProtocol.hexString(data))

        let frames = BudsProtocol.parseFrames(from: data)
        for frame in frames {
            if frame.isCommand, frame.flag == 0xC7, let w = writeChar {
                let ack = BudsProtocol.buildAck(opcode: frame.opcode, sn: frame.sn)
                peripheral.writeValue(ack, for: w, type: .withoutResponse)
            }
            BudsProtocol.applyFrame(frame, to: &state)
        }
        commitState()
    }
}
