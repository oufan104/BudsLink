import SwiftUI
import PhotosUI
import UIKit

// MARK: - iOS 26 原生 Liquid Glass 兼容修饰符
extension View {
    @ViewBuilder
    func liquidGlassCard(cornerRadius: CGFloat = 22, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            if let tint {
                self.glassEffect(.regular.tint(tint), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            } else {
                self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        } else {
            self
                .background(
                    ZStack {
                        Color(red: 28/255, green: 28/255, blue: 30/255).opacity(0.8)
                        if let tint {
                            tint.opacity(0.18)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(.white.opacity(0.1), lineWidth: 0.8)
                )
        }
    }

    @ViewBuilder
    func liquidGlassCapsule(tint: Color? = nil, interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            if let tint {
                self.glassEffect(
                    interactive ? .regular.tint(tint).interactive() : .regular.tint(tint),
                    in: .capsule
                )
            } else {
                self.glassEffect(
                    interactive ? .regular.interactive() : .regular,
                    in: .capsule
                )
            }
        } else {
            self
                .background(
                    Capsule().fill(tint ?? .white.opacity(0.12))
                )
                .overlay(
                    Capsule().stroke(.white.opacity(0.18), lineWidth: 0.8)
                )
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var ble: BudsBLEManager

    @State private var liveIslandOn = LiveActivityManager.isActive
    @State private var selectedVideoItem: PhotosPickerItem?
    @State private var heroVideoURL: URL? = Self.savedVideoURL()
    @State private var showGuide = false
    @State private var showLogs = false
    @State private var showAbout = false

    // 120Hz 像素级跟手连续进度：0.0 = 通透, 1.0 = 降噪, 2.0 = 关闭
    @State private var dragFraction: CGFloat? = nil
    @State private var lastHapticIndex: Int = 1
    @State private var isDraggingSlider = false

    private static let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)
    private static let appleGreen = Color(red: 0.19, green: 0.82, blue: 0.35)
    private static let orderedModes: [ANCMode] = [.transparency, .anc, .off]

    private static func savedVideoURL() -> URL? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url = docs.appendingPathComponent("hero_video.mov")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func index(for mode: ANCMode) -> Int {
        Self.orderedModes.firstIndex(of: mode) ?? 1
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
            // 纯黑 OLED 底 + 极克制苹果蓝环境光（衬托 Liquid Glass 折射）
            Color.black.ignoresSafeArea()
            RadialGradient(
                colors: [Self.appleBlue.opacity(0.22), Color(red: 0.12, green: 0.25, blue: 0.55).opacity(0.08), .clear],
                center: UnitPoint(x: 0.5, y: 0.14),
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [Color(red: 0.06, green: 0.36, blue: 0.82).opacity(0.14), .clear],
                center: UnitPoint(x: 0.5, y: 0.58),
                startRadius: 10,
                endRadius: 260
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

                    recordingCard

                    findBudsCard

                    systemCard

                    if showLogs {
                        logDrawer
                    }

                    Spacer(minLength: 26)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
        }
        .onAppear {
            liveIslandOn = LiveActivityManager.isActive
            lastHapticIndex = index(for: ble.state.ancMode)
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
        .sheet(isPresented: $showAbout) {
            AboutView()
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
                        .foregroundStyle(Color(white: 0.78))
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color(white: 0.66))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6.5)
            }
            .buttonStyle(.plain)
            .liquidGlassCapsule(interactive: true)
        }
        .padding(.horizontal, 2)
    }

    private var batteryCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text("实时电量")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(white: 0.68))
                Spacer()
                Text(ble.state.isConnected ? "GATT 同步" : "FD2D 广播读取")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color(white: 0.5))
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
        .liquidGlassCard(cornerRadius: 24)
    }

    // 120Hz 像素级跟手 + iOS 26 原生 Liquid Glass 聆听模式胶囊拉条（左：通透模式 ｜ 中：降噪 ｜ 右：关闭）
    private var listeningModeCard: some View {
        let currentFloat = dragFraction ?? CGFloat(index(for: ble.state.ancMode))
        let highlightedIdx = max(0, min(2, Int(round(currentFloat))))
        let highlightedMode = Self.orderedModes[highlightedIdx]

        return VStack(spacing: 12) {
            HStack {
                Text("聆听模式")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(white: 0.78))
                Spacer()
                Text(isDraggingSlider ? displayLabel(for: highlightedMode) : "跟手滑动或点按切换")
                    .font(.system(size: 10.5, weight: isDraggingSlider ? .semibold : .medium))
                    .foregroundStyle(isDraggingSlider ? Self.appleBlue : Color(white: 0.48))
            }

            VStack(spacing: 8) {
                GeometryReader { geo in
                    let totalW = max(1, geo.size.width)
                    let inset: CGFloat = 4
                    let slotW = (totalW - inset * 2) / 3.0
                    let thumbOffsetX = inset + currentFloat * slotW

                    ZStack(alignment: .leading) {
                        // 外层液态玻璃胶囊轨道
                        Capsule()
                            .fill(.clear)
                            .liquidGlassCapsule(interactive: false)

                        // 连续跟手液态玻璃苹果蓝滑块
                        Capsule()
                            .fill(Self.appleBlue.opacity(0.92))
                            .frame(width: slotW, height: 54)
                            .scaleEffect(isDraggingSlider ? 1.07 : 1.0)
                            .shadow(color: Self.appleBlue.opacity(isDraggingSlider ? 0.58 : 0.35), radius: isDraggingSlider ? 14 : 8, y: 2)
                            .liquidGlassCapsule(tint: Self.appleBlue.opacity(0.45), interactive: true)
                            .offset(x: thumbOffsetX)
                            .animation(
                                isDraggingSlider ? nil : .interactiveSpring(response: 0.28, dampingFraction: 0.78),
                                value: thumbOffsetX
                            )
                            .animation(.easeOut(duration: 0.16), value: isDraggingSlider)

                        // 3 个 1:1 苹果原生聆听模式图标
                        HStack(spacing: 0) {
                            ForEach(0..<3, id: \.self) { idx in
                                let mode = Self.orderedModes[idx]
                                let isSelected = highlightedIdx == idx
                                ListeningModeIcon(
                                    mode: mode,
                                    size: 28,
                                    color: isSelected ? .white : Color(white: 0.84)
                                )
                                .frame(width: slotW, height: 54)
                            }
                        }
                        .padding(.horizontal, inset)
                    }
                    .frame(width: totalW, height: 62)
                    .contentShape(Capsule())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let clampedX = max(inset, min(totalW - inset, value.location.x))
                                let frac = max(0, min(2, (clampedX - inset - slotW * 0.5) / slotW))
                                if !isDraggingSlider {
                                    isDraggingSlider = true
                                }
                                dragFraction = frac

                                let idx = max(0, min(2, Int(round(frac))))
                                if idx != lastHapticIndex {
                                    lastHapticIndex = idx
                                    UISelectionFeedbackGenerator().selectionChanged()
                                }
                            }
                            .onEnded { value in
                                let clampedX = max(0, min(totalW, value.location.x))
                                let rawIdx = Int(max(0, min(2, floor((clampedX / totalW) * 3.0))))
                                let targetMode = Self.orderedModes[rawIdx]

                                withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.78)) {
                                    isDraggingSlider = false
                                    dragFraction = nil
                                }

                                if targetMode != ble.state.ancMode {
                                    lastHapticIndex = rawIdx
                                    haptic(.medium)
                                    ble.send(.setANC(targetMode))
                                } else {
                                    haptic(.soft)
                                }
                            }
                    )
                }
                .frame(height: 62)

                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { idx in
                        let mode = Self.orderedModes[idx]
                        let isSelected = highlightedIdx == idx
                        Text(displayLabel(for: mode))
                            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? .white : Color(white: 0.58))
                            .frame(maxWidth: .infinity)
                    }
                }
            }

            if ble.state.ancMode == .transparency {
                Divider().background(.white.opacity(0.08))
                transparencySubModeBar
            } else if ble.state.ancMode == .anc {
                Divider().background(.white.opacity(0.08))
                ancDepthControls
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 24)
        .animation(.easeInOut(duration: 0.22), value: ble.state.ancMode)
    }

    private var transparencySubModeBar: some View {
        VStack(spacing: 8) {
            HStack {
                Text("通透增强")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color(white: 0.65))
                Spacer()
                Text(ble.state.transparencySubMode.label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.cyan)
            }
            HStack(spacing: 6) {
                ForEach(TransparencySubMode.allCases, id: \.rawValue) { sub in
                    let isActive = ble.state.transparencySubMode == sub
                    Button {
                        haptic(.light)
                        ble.send(.setTransparencyWithSubMode(sub))
                    } label: {
                        Text(sub.label)
                            .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                            .foregroundStyle(isActive ? .white : Color(white: 0.72))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(isActive ? Self.appleBlue.opacity(0.85) : .white.opacity(0.08))
                            )
                            .overlay(
                                Capsule().stroke(isActive ? .white.opacity(0.28) : .white.opacity(0.1), lineWidth: 0.6)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var ancDepthControls: some View {
        VStack(spacing: 10) {
            VStack(spacing: 8) {
                HStack {
                    Text("降噪强度")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color(white: 0.65))
                    Spacer()
                    Text(ble.state.adaptiveANC ? "自适应调节中" : ble.state.ancLevel.label)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Self.appleBlue)
                }
                HStack(spacing: 6) {
                    ForEach(ANCLevel.allCases, id: \.rawValue) { level in
                        let isActive = !ble.state.adaptiveANC && ble.state.ancLevel == level
                        Button {
                            haptic(.light)
                            ble.send(.setANCWithLevel(level))
                        } label: {
                            Text(level.shortLabel)
                                .font(.system(size: 12.5, weight: isActive ? .semibold : .medium))
                                .foregroundStyle(isActive ? .white : Color(white: 0.72))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule().fill(isActive ? Self.appleBlue.opacity(0.85) : .white.opacity(0.08))
                                )
                                .overlay(
                                    Capsule().stroke(isActive ? .white.opacity(0.28) : .white.opacity(0.1), lineWidth: 0.6)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "waveform.badge.magnifyingglass")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(ble.state.adaptiveANC ? Self.appleBlue : Color(white: 0.65))
                    Text("自适应降噪")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.white)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { ble.state.adaptiveANC },
                    set: { val in
                        haptic(.light)
                        ble.send(.setAdaptiveANC(val))
                    }
                ))
                .labelsHidden()
                .tint(Self.appleBlue)
            }
            .padding(.top, 2)
        }
    }

    private var recordingCard: some View {
        let recording = ble.state.isRecording
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text("耳机独立录音")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(.white)
                    HStack(spacing: 4) {
                        Circle()
                            .fill(recording ? Color.red : Color(white: 0.45))
                            .frame(width: 6, height: 6)
                        Text(recording ? "正在录音" : "未录音")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(recording ? Color.red : Color(white: 0.56))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule().fill(recording ? Color.red.opacity(0.18) : .white.opacity(0.08))
                    )
                }
                Text("录音保存在耳机内置存储，稍后可在小米耳机 App 导入")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color(white: 0.56))
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button {
                haptic(.medium)
                ble.send(.setRecording(!recording))
            } label: {
                ZStack {
                    Circle()
                        .stroke(recording ? Color.red.opacity(0.55) : .white.opacity(0.28), lineWidth: 2.2)
                        .frame(width: 50, height: 50)
                    if recording {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.red)
                            .frame(width: 19, height: 19)
                    } else {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 38, height: 38)
                    }
                }
                .animation(.spring(response: 0.25, dampingFraction: 0.72), value: recording)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 22, tint: recording ? Color.red.opacity(0.2) : nil)
    }

    private var findBudsCard: some View {
        let appleOrange = Color(red: 1.0, green: 0.58, blue: 0.0)
        return VStack(spacing: 11) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "bell.and.waves.left.and.right.fill")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(ble.state.isRingingAny ? appleOrange : Self.appleBlue)
                    Text("查找耳机")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                }
                Spacer()
                Text("请勿在佩戴时响铃")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color(white: 0.5))
            }

            Button {
                haptic(.medium)
                ble.send(.setFindBuds(target: .both, ringing: !ble.state.isRingingBoth))
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(ble.state.isRingingBoth ? appleOrange : Self.appleBlue.opacity(0.24))
                            .frame(width: 34, height: 34)
                        Image(systemName: "bell.and.waves.left.and.right.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("两侧耳机")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(ble.state.isRingingBoth ? "响铃中 · 点击停止" : "点击播放提示音")
                            .font(.system(size: 11))
                            .foregroundStyle(ble.state.isRingingBoth ? appleOrange : Color(white: 0.6))
                    }
                    Spacer()
                    Image(systemName: ble.state.isRingingBoth ? "stop.fill" : "play.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(ble.state.isRingingBoth ? appleOrange : Color(white: 0.65))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(ble.state.isRingingBoth ? appleOrange.opacity(0.2) : .white.opacity(0.07))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(ble.state.isRingingBoth ? appleOrange.opacity(0.6) : .white.opacity(0.12), lineWidth: 0.7)
                )
            }
            .buttonStyle(.plain)

            HStack(spacing: 10) {
                findSideButton(
                    title: "仅左侧",
                    symbol: "l.circle.fill",
                    isRinging: ble.state.ringingLeft,
                    action: {
                        haptic(.medium)
                        ble.send(.setFindBuds(target: .left, ringing: !ble.state.ringingLeft))
                    }
                )
                findSideButton(
                    title: "仅右侧",
                    symbol: "r.circle.fill",
                    isRinging: ble.state.ringingRight,
                    action: {
                        haptic(.medium)
                        ble.send(.setFindBuds(target: .right, ringing: !ble.state.ringingRight))
                    }
                )
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 24, tint: ble.state.isRingingAny ? appleOrange.opacity(0.18) : nil)
    }

    private func findSideButton(title: String, symbol: String, isRinging: Bool, action: @escaping () -> Void) -> some View {
        let appleOrange = Color(red: 1.0, green: 0.58, blue: 0.0)
        return Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(isRinging ? appleOrange : Self.appleBlue)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(isRinging ? "响铃中" : "点击响铃")
                        .font(.system(size: 10.5))
                        .foregroundStyle(isRinging ? appleOrange : Color(white: 0.56))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(isRinging ? appleOrange.opacity(0.2) : .white.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(isRinging ? appleOrange.opacity(0.6) : .white.opacity(0.12), lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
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
                    icon: "person.wave.2.fill",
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
                    Text("1. 控制中心单意互斥开关：下拉点左上角 + -> 添加控制 -> 搜 BudsLink，放入「深度降噪」「轻度降噪」「环境通透」「人声通透」（最多亮 1 颗，全灭=关闭），以及「耳机独立录音」。")
                    Text("2. 控制中心拼装 2×2 查找模块：上面放一个拉成 2×1 的「查找双耳」，下面并排两个 1×1「查找左耳」「查找右耳」。")
                    Text("3. 主屏幕桌面：长按桌面 -> + -> BudsLink，新增「精细控制面板 (4×2)」双排分段胶囊拉条（环境/人声通透 + 轻度/深度降噪/关闭 + 录音）以及「查找耳机 (2×2)」卡片。")
                    Text("4. 自动弹灵动岛：快捷指令自动化里，在「在灵动岛显示耳机状态」后紧跟「前往主屏幕」。")
                }
                .font(.system(size: 12))
                .foregroundStyle(Color(white: 0.65))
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

            Divider().background(.white.opacity(0.08))

            Button {
                haptic(.light)
                showAbout = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 15.5))
                        .foregroundStyle(Self.appleBlue)
                        .frame(width: 24)
                    Text("关于 BudsLink")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.5.1")")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(Color(white: 0.52))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(white: 0.4))
                }
                .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .liquidGlassCard(cornerRadius: 22)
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
        .liquidGlassCard(cornerRadius: 16)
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
        guard let level else { return .white.opacity(0.16) }
        if charging { return Color(red: 0.19, green: 0.82, blue: 0.35) }
        if level <= 20 { return .red }
        if level <= 35 { return .orange }
        return Color(red: 0.19, green: 0.82, blue: 0.35)
    }

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.14), lineWidth: 4.5)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.35), value: progress)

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
                .foregroundStyle(Color(white: 0.65))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.white.opacity(0.07), lineWidth: 0.6)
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
                    .foregroundStyle((isActive || alwaysTintIcon) ? .white : Color(white: 0.8))
                    .frame(width: 32, height: 32)
                    .background(
                        (isActive || alwaysTintIcon) ? appleBlue : .white.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                Spacer()
                Text(badge)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(isActive ? appleBlue : Color(white: 0.56))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color(white: 0.58))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 22, tint: isActive ? appleBlue.opacity(0.28) : nil)
    }
}
