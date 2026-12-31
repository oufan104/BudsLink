import SwiftUI
import PhotosUI
import UIKit

struct ContentView: View {
    @EnvironmentObject private var ble: BudsBLEManager
    @Namespace private var ancNamespace

    @State private var liveIslandOn = LiveActivityManager.isActive
    @State private var selectedVideoItem: PhotosPickerItem?
    @State private var heroVideoURL: URL? = Self.savedVideoURL()
    @State private var showGuide = false
    @State private var showLogs = false
    @State private var dragHoverMode: ANCMode? = nil

    private static let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)
    private static let appleGreen = Color(red: 0.19, green: 0.82, blue: 0.35)
    private static let cardBg = Color(red: 28/255, green: 28/255, blue: 30/255).opacity(0.82)
    private static let orderedModes: [ANCMode] = [.transparency, .anc, .off]

    private static func savedVideoURL() -> URL? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url = docs.appendingPathComponent("hero_video.mov")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func displayLabel(for mode: ANCMode) -> String {
        switch mode {
        case .transparency: return "通透模式"
        case .anc: return "降噪"
        case .off: return "关闭"
        }
    }

    var body: some View {
        ZStack {
            // 方案 A · 纯黑 OLED + 极克制苹果蓝顶部氛围光
            Color.black.ignoresSafeArea()
            RadialGradient(
                colors: [Self.appleBlue.opacity(0.14), .clear],
                center: UnitPoint(x: 0.5, y: 0.12),
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    headerBar

                    HeroMediaView(
                        videoURL: heroVideoURL,
                        deviceName: ble.state.deviceName,
                        statusLine: ble.state.statusSummary,
                        codecTag: ble.state.eqMode.fullLabel
                    )

                    batteryCard

                    listeningModeCard

                    dualAudioTiles

                    systemCard

                    if showLogs {
                        logDrawer
                    }

                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
        }
        .onAppear {
            liveIslandOn = LiveActivityManager.isActive
            if ble.bluetoothState == .poweredOn && !ble.state.isConnected {
                ble.startDiscoveryAndConnect()
            }
        }
        .onChange(of: selectedVideoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let movie = try? await newItem.loadTransferable(type: HeroVideoTransferable.self) {
                    await MainActor.run {
                        self.heroVideoURL = movie.url
                        haptic(.medium)
                    }
                }
            }
        }
    }

    private var headerBar: some View {
        HStack {
            Text("BudsLink")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
            Spacer()
            Button {
                haptic(.light)
                ble.forceReconnect()
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(ble.state.isConnected ? Self.appleGreen : Color.orange)
                        .frame(width: 6.5, height: 6.5)
                    Text(ble.state.connectionSource)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color(white: 0.72))
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color(white: 0.6))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Self.cardBg, in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.1), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 2)
    }

    private var batteryCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text("实时电量")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(white: 0.62))
                Spacer()
                Text(ble.state.isConnected ? "GATT 同步" : "FD2D 广播读取")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color(white: 0.48))
            }

            HStack(spacing: 10) {
                BatteryRingItem(
                    label: "左耳 L",
                    level: ble.state.leftBattery,
                    charging: ble.state.leftCharging
                )
                BatteryRingItem(
                    label: "右耳 R",
                    level: ble.state.rightBattery,
                    charging: ble.state.rightCharging
                )
                BatteryRingItem(
                    label: "充电盒",
                    level: ble.state.caseBattery,
                    charging: ble.state.caseCharging
                )
            }
        }
        .padding(14)
        .background(Self.cardBg, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.09), lineWidth: 0.8)
        )
    }

    // 1:1 复刻苹果原生 AirPods Pro「聆听模式」大胶囊拉条（左通透 ｜ 中降噪 ｜ 右关闭，支持点按与手指滑动）
    private var listeningModeCard: some View {
        let activeMode = dragHoverMode ?? ble.state.ancMode

        return VStack(spacing: 12) {
            HStack {
                Text("聆听模式")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(white: 0.72))
                Spacer()
                Text("可左右滑动或点按切换")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color(white: 0.46))
            }

            VStack(spacing: 8) {
                GeometryReader { geo in
                    let width = max(1, geo.size.width)
                    let slotWidth = (width - 8) / 3.0

                    ZStack(alignment: .leading) {
                        // 外层毛玻璃胶囊轨道
                        Capsule()
                            .fill(.white.opacity(0.11))
                            .overlay(
                                Capsule()
                                    .stroke(.white.opacity(0.18), lineWidth: 0.8)
                            )

                        // 三个按钮槽位
                        HStack(spacing: 0) {
                            ForEach(Self.orderedModes, id: \.rawValue) { mode in
                                let isSelected = activeMode == mode
                                Button {
                                    haptic(.medium)
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.76)) {
                                        ble.send(.setANC(mode))
                                    }
                                } label: {
                                    ZStack {
                                        if isSelected {
                                            Capsule()
                                                .fill(Self.appleBlue)
                                                .shadow(color: Self.appleBlue.opacity(0.45), radius: 10, x: 0, y: 2)
                                                .padding(4)
                                                .matchedGeometryEffect(id: "listeningThumb", in: ancNamespace)
                                        }
                                        ListeningModeIcon(
                                            mode: mode,
                                            size: 28,
                                            color: isSelected ? .white : Color(white: 0.82)
                                        )
                                    }
                                    .frame(width: slotWidth, height: 54)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                    .contentShape(Capsule())
                    .gesture(
                        DragGesture(minimumDistance: 6)
                            .onChanged { value in
                                let ratio = max(0, min(0.999, value.location.x / width))
                                let index = Int(ratio * 3.0)
                                let hovered = Self.orderedModes[index]
                                if hovered != (dragHoverMode ?? ble.state.ancMode) {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                    withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                                        dragHoverMode = hovered
                                    }
                                }
                            }
                            .onEnded { value in
                                let ratio = max(0, min(0.999, value.location.x / width))
                                let index = Int(ratio * 3.0)
                                let chosen = Self.orderedModes[index]
                                dragHoverMode = nil
                                if chosen != ble.state.ancMode {
                                    haptic(.medium)
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.76)) {
                                        ble.send(.setANC(chosen))
                                    }
                                }
                            }
                    )
                }
                .frame(height: 62)

                // 胶囊正下方 3 个模式标签
                HStack(spacing: 0) {
                    ForEach(Self.orderedModes, id: \.rawValue) { mode in
                        let isSelected = activeMode == mode
                        Text(displayLabel(for: mode))
                            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? .white : Color(white: 0.56))
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .padding(14)
        .background(Self.cardBg, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.09), lineWidth: 0.8)
        )
    }

    private var dualAudioTiles: some View {
        HStack(spacing: 12) {
            Button {
                haptic(.light)
                ble.send(.setEQ(ble.state.eqMode.toggled))
            } label: {
                AudioFeatureTile(
                    icon: "slider.vertical.3",
                    title: ble.state.eqMode.label,
                    subtitle: ble.state.eqMode.subtitle,
                    badge: "点击切换",
                    isActive: ble.state.eqMode == .harmanMaster,
                    alwaysTintIcon: true
                )
            }
            .buttonStyle(.plain)

            Button {
                haptic(.medium)
                ble.send(.setSpatial(!ble.state.spatialAudio))
            } label: {
                AudioFeatureTile(
                    icon: "spatial.capture.fill",
                    title: "沉浸声",
                    subtitle: "空间音频声场",
                    badge: ble.state.spatialAudio ? "已开启" : "已关闭",
                    isActive: ble.state.spatialAudio,
                    alwaysTintIcon: false
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var systemCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "capsule.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Self.appleBlue)
                    .frame(width: 24)
                Text("在灵动岛保持显示")
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(.white)
                Spacer()
                Toggle("", isOn: Binding(
                    get: { liveIslandOn },
                    set: { newVal in
                        haptic(.light)
                        liveIslandOn = newVal
                        if newVal {
                            LiveActivityManager.startOrUpdate(with: ble.state)
                        } else {
                            LiveActivityManager.stopAll()
                        }
                    }
                ))
                .labelsHidden()
                .tint(Self.appleBlue)
            }
            .padding(.vertical, 12)

            Divider().background(.white.opacity(0.08))

            PhotosPicker(selection: $selectedVideoItem, matching: .videos) {
                HStack(spacing: 12) {
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color(white: 0.72))
                        .frame(width: 24)
                    Text("更换顶部耳机宣传片")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(heroVideoURL == nil ? "选择视频" : "已自定义")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color(white: 0.55))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(white: 0.4))
                }
                .padding(.vertical, 12)
            }
            .buttonStyle(.plain)

            if heroVideoURL != nil {
                Divider().background(.white.opacity(0.08))
                Button {
                    if let url = heroVideoURL {
                        try? FileManager.default.removeItem(at: url)
                    }
                    heroVideoURL = nil
                    haptic(.light)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "photo")
                            .font(.system(size: 15))
                            .foregroundStyle(Color(white: 0.6))
                            .frame(width: 24)
                        Text("恢复默认官方产品图")
                            .font(.system(size: 14))
                            .foregroundStyle(Color(white: 0.75))
                        Spacer()
                    }
                    .padding(.vertical, 11)
                }
                .buttonStyle(.plain)
            }

            Divider().background(.white.opacity(0.08))

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showGuide.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 15))
                        .foregroundStyle(Color(white: 0.7))
                        .frame(width: 24)
                    Text("控制中心 / 操作按钮 / 自动弹岛")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: showGuide ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(white: 0.45))
                }
                .padding(.vertical, 12)
            }
            .buttonStyle(.plain)

            if showGuide {
                VStack(alignment: .leading, spacing: 6) {
                    Text("1. 控制中心：下拉点左上角 + -> 添加控制 -> 搜 BudsLink，把「通透模式」「降噪」「关闭」3 个按钮并排拖到音量条下方。")
                    Text("2. 操作按钮：设置 -> 操作按钮 -> 快捷指令 -> 选择「循环切换聆听模式」。")
                    Text("3. 自动弹灵动岛：快捷指令 -> 自动化 -> 蓝牙 -> Xiaomi Buds 5 Pro -> 已连接 -> 立即运行 -> 添加「在灵动岛显示耳机状态」。")
                }
                .font(.system(size: 12))
                .foregroundStyle(Color(white: 0.62))
                .padding(.bottom, 12)
            }

            Divider().background(.white.opacity(0.08))

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showLogs.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "terminal")
                        .font(.system(size: 15))
                        .foregroundStyle(Color(white: 0.6))
                        .frame(width: 24)
                    Text("BLE 协议实时日志 (AF07 / AF08)")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(Color(white: 0.78))
                    Spacer()
                    Text("\(ble.logs.count)")
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Color(white: 0.5))
                }
                .padding(.vertical, 11)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .background(Self.cardBg, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.09), lineWidth: 0.8)
        )
    }

    private var logDrawer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if ble.logs.isEmpty {
                Text("暂无 BLE 报文记录")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Color(white: 0.5))
            } else {
                ForEach(ble.logs.prefix(12)) { entry in
                    HStack(alignment: .top, spacing: 6) {
                        Text(entry.time)
                            .foregroundStyle(Color(white: 0.42))
                        Text(entry.direction)
                            .foregroundStyle(entry.direction == "TX" ? Self.appleBlue : (entry.direction == "RX" ? Self.appleGreen : .orange))
                            .frame(width: 26, alignment: .leading)
                        Text(entry.message)
                            .foregroundStyle(Color(white: 0.82))
                            .lineLimit(2)
                    }
                    .font(.system(size: 10.5, design: .monospaced))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 0.7)
        )
    }
}

private struct BatteryRingItem: View {
    let label: String
    let level: Int?
    let charging: Bool

    private var progress: Double {
        guard let level else { return 0 }
        return max(0, min(1, Double(level) / 100.0))
    }

    private var ringColor: Color {
        guard let level else { return .white.opacity(0.15) }
        if charging { return Color(red: 0.19, green: 0.82, blue: 0.35) }
        if level <= 20 { return .red }
        if level <= 35 { return .orange }
        return Color(red: 0.19, green: 0.82, blue: 0.35)
    }

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.11), lineWidth: 4.5)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.4), value: progress)

                if let level {
                    HStack(spacing: 1) {
                        if charging {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 8.5))
                                .foregroundStyle(Color(red: 0.19, green: 0.82, blue: 0.35))
                        }
                        Text("\(level)%")
                            .font(.system(size: 12, weight: .bold).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                } else {
                    Text("--")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color(white: 0.45))
                }
            }
            .frame(width: 56, height: 56)

            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color(white: 0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.white.opacity(0.05), lineWidth: 0.6)
        )
    }
}

private struct AudioFeatureTile: View {
    let icon: String
    let title: String
    let subtitle: String
    let badge: String
    let isActive: Bool
    let alwaysTintIcon: Bool

    private let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle((isActive || alwaysTintIcon) ? .white : Color(white: 0.78))
                    .frame(width: 32, height: 32)
                    .background(
                        (isActive || alwaysTintIcon) ? appleBlue : .white.opacity(0.1),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                Spacer()
                Text(badge)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(isActive ? appleBlue : Color(white: 0.52))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color(white: 0.55))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                Color(red: 28/255, green: 28/255, blue: 30/255).opacity(0.84)
                if isActive {
                    LinearGradient(
                        colors: [appleBlue.opacity(0.2), .clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(isActive ? appleBlue.opacity(0.48) : .white.opacity(0.09), lineWidth: 0.9)
        )
    }
}
