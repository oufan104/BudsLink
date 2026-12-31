import SwiftUI

/// 1:1 复刻苹果原生 AirPods Pro「聆听模式」图标（矢量）
/// - transparency: 人头肩 + 环绕头部 10 颗圆点
/// - anc: 人头肩 + 环绕头部饱满闭合圆弧环
/// - off: 干净的人头肩轮廓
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
        Canvas { ctx, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let s = min(w, h)
            let cx = w * 0.5
            let headCenterY = h * 0.44
            let headRadius = s * 0.145

            // 1. 实心人头
            let headRect = CGRect(
                x: cx - headRadius,
                y: headCenterY - headRadius,
                width: headRadius * 2,
                height: headRadius * 2
            )
            ctx.fill(Path(ellipseIn: headRect), with: .color(color))

            // 2. 实心圆润肩膀（半椭圆底托）
            let shoulderW = s * 0.52
            let shoulderH = s * 0.25
            let shoulderTopY = headCenterY + headRadius * 1.15
            let shoulderRect = CGRect(
                x: cx - shoulderW * 0.5,
                y: shoulderTopY,
                width: shoulderW,
                height: shoulderH * 1.55
            )
            var shoulderPath = Path()
            shoulderPath.addRoundedRect(
                in: shoulderRect,
                cornerRadii: RectangleCornerRadii(
                    topLeading: shoulderH * 0.85,
                    bottomLeading: s * 0.08,
                    bottomTrailing: s * 0.08,
                    topTrailing: shoulderH * 0.85
                )
            )
            // 裁切到底部对齐
            let clipRect = CGRect(x: 0, y: 0, width: w, height: shoulderTopY + shoulderH * 0.82)
            ctx.drawLayer { layerCtx in
                layerCtx.clip(to: Path(clipRect))
                layerCtx.fill(shoulderPath, with: .color(color))
            }

            // 3. 外圈声学特征
            let ringRadius = s * 0.34
            switch mode {
            case .transparency:
                // 环绕头部的 10 颗均匀圆点弧环（从左下到右下）
                let dotCount = 10
                let dotR = s * 0.044
                let startDeg = 198.0
                let endDeg = 342.0
                let spanDeg = endDeg - startDeg
                for i in 0..<dotCount {
                    let frac = Double(i) / Double(dotCount - 1)
                    let rad = (startDeg + spanDeg * frac) * .pi / 180.0
                    let dx = cx + CGFloat(cos(rad)) * ringRadius
                    let dy = headCenterY + CGFloat(sin(rad)) * ringRadius
                    let dotRect = CGRect(x: dx - dotR, y: dy - dotR, width: dotR * 2, height: dotR * 2)
                    ctx.fill(Path(ellipseIn: dotRect), with: .color(color))
                }
            case .anc:
                // 环绕头部的饱满闭合圆弧环
                var arc = Path()
                arc.addArc(
                    center: CGPoint(x: cx, y: headCenterY),
                    radius: ringRadius,
                    startAngle: .degrees(160),
                    endAngle: .degrees(20),
                    clockwise: false
                )
                ctx.stroke(
                    arc,
                    with: .color(color),
                    style: StrokeStyle(lineWidth: s * 0.082, lineCap: .round)
                )
            case .off:
                // 关闭模式：仅干净轮廓
                break
            }
        }
        .frame(width: size, height: size)
    }
}
