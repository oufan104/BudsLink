import SwiftUI

/// 纯声明式矢量肩膀轮廓（完全兼容 WidgetKit / ActivityKit 锁屏归档渲染，禁用 Canvas）
private struct ShoulderArchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let rTop = h * 0.85
        let rBot = h * 0.22
        return Path { p in
            p.move(to: CGPoint(x: 0, y: rTop))
            p.addQuadCurve(to: CGPoint(x: rTop, y: 0), control: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: w - rTop, y: 0))
            p.addQuadCurve(to: CGPoint(x: w, y: rTop), control: CGPoint(x: w, y: 0))
            p.addLine(to: CGPoint(x: w, y: h - rBot))
            p.addQuadCurve(to: CGPoint(x: w - rBot, y: h), control: CGPoint(x: w, y: h))
            p.addLine(to: CGPoint(x: rBot, y: h))
            p.addQuadCurve(to: CGPoint(x: 0, y: h - rBot), control: CGPoint(x: 0, y: h))
            p.closeSubpath()
        }
    }
}

/// 1:1 复刻苹果原生 AirPods Pro「聆听模式」图标（100% 纯声明式 SwiftUI 矢量，支持锁屏/灵动岛/小组件）
public struct ListeningModeIcon: View {
    public let mode: ANCMode
    public var size: CGFloat = 24
    public var color: Color = .white

    public init(mode: ANCMode, size: CGFloat = 24, color: Color = .white) {
        self.mode = mode
        self.size = size
        self.color = color
    }

    public var body: some View {
        let headD = size * 0.29
        let headOffsetY = -size * 0.06
        let shoulderW = size * 0.52
        let shoulderH = size * 0.23
        let shoulderOffsetY = size * 0.24
        let ringD = size * 0.68
        let ringRadius = ringD * 0.5
        let dotD = size * 0.09

        ZStack {
            // 1. 外圈声学特征（使用纯 Circle / Trim，WidgetKit 原生归档安全）
            switch mode {
            case .transparency:
                ForEach(0..<10, id: \.self) { i in
                    let startDeg = 198.0
                    let endDeg = 342.0
                    let deg = startDeg + (endDeg - startDeg) * Double(i) / 9.0
                    let rad = deg * Double.pi / 180.0
                    Circle()
                        .fill(color)
                        .frame(width: dotD, height: dotD)
                        .offset(
                            x: CGFloat(cos(rad)) * ringRadius,
                            y: headOffsetY + CGFloat(sin(rad)) * ringRadius
                        )
                }
            case .anc:
                Circle()
                    .trim(from: 0.0, to: 0.61)
                    .stroke(color, style: StrokeStyle(lineWidth: size * 0.082, lineCap: .round))
                    .frame(width: ringD, height: ringD)
                    .rotationEffect(.degrees(160))
                    .offset(y: headOffsetY)
            case .off:
                EmptyView()
            }

            // 2. 实心人头
            Circle()
                .fill(color)
                .frame(width: headD, height: headD)
                .offset(y: headOffsetY)

            // 3. 实心圆润肩膀
            ShoulderArchShape()
                .fill(color)
                .frame(width: shoulderW, height: shoulderH)
                .offset(y: shoulderOffsetY)
        }
        .frame(width: size, height: size)
    }
}
