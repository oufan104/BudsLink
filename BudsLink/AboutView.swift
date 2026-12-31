import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.5.1"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "9"
    }

    private let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)
    private let repoURL = URL(string: "https://github.com/oufan104/BudsLink")!

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            RadialGradient(
                colors: [appleBlue.opacity(0.22), .clear],
                center: UnitPoint(x: 0.5, y: 0.14),
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    // 顶部导航栏
                    HStack {
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(white: 0.8))
                                .frame(width: 30, height: 30)
                        }
                        .buttonStyle(.plain)
                        .liquidGlassCapsule(interactive: true)
                    }
                    .padding(.top, 10)

                    // 品牌与真透明耳机图标
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(appleBlue.opacity(0.18))
                                .frame(width: 112, height: 112)
                                .blur(radius: 24)
                            Image("BudsThumb")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 96, height: 96)
                                .shadow(color: .black.opacity(0.5), radius: 12, y: 6)
                        }

                        Text("BudsLink")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white)

                        Text("Native iOS Companion for Xiaomi Buds 5 Pro Wi-Fi")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(Color(white: 0.6))
                            .multilineTextAlignment(.center)

                        Text("Version \(appVersion) (Build \(buildNumber))")
                            .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                            .foregroundStyle(appleBlue)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .liquidGlassCapsule(tint: appleBlue.opacity(0.18), interactive: false)
                    }
                    .padding(.bottom, 4)

                    // 项目归属卡片（正式）
                    VStack(alignment: .leading, spacing: 14) {
                        Text("项目归属")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(white: 0.58))

                        CreditRow(
                            role: "构想与产品定义",
                            enRole: "Conceived & Directed by",
                            name: "Oufan Zhou"
                        )

                        Divider().background(.white.opacity(0.08))

                        CreditRow(
                            role: "协议逆向与工程实现",
                            enRole: "Engineered & Built by",
                            name: "Antigravity"
                        )

                        Divider().background(.white.opacity(0.08))

                        Text("BudsLink 由 Oufan Zhou 提出原始构想并主导产品形态、功能边界与交互审美；底层 BLE 私有控制协议（AF00 / FD2D）逆向解析、iOS 原生 SwiftUI 架构、ActivityKit 灵动岛与锁屏实时活动、控制中心扩展及 GitHub Actions 全自动 OTA 发布流水线均由 Antigravity 协同完成。")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(Color(white: 0.72))
                            .lineSpacing(4)
                    }
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 24)

                    // 技术规格卡片
                    VStack(spacing: 0) {
                        SpecRow(label: "控制协议", value: "Xiaomi BLE · AF00 (AF07 / AF08)")
                        Divider().background(.white.opacity(0.08))
                        SpecRow(label: "广播解析", value: "FD2D 零连接实时三电量")
                        Divider().background(.white.opacity(0.08))
                        SpecRow(label: "界面架构", value: "SwiftUI · iOS 26 Liquid Glass")
                        Divider().background(.white.opacity(0.08))
                        SpecRow(label: "分发机制", value: "GitHub Actions · AltStore 2.0 源")
                    }
                    .padding(.horizontal, 16)
                    .liquidGlassCard(cornerRadius: 24)

                    // 仓库链接
                    Link(destination: repoURL) {
                        HStack(spacing: 10) {
                            Image(systemName: "chevron.left.forwardslash.chevron.right")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(appleBlue)
                            Text("查看 GitHub 开源仓库")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Color(white: 0.5))
                        }
                        .padding(16)
                    }
                    .liquidGlassCard(cornerRadius: 20)

                    Text("© 2026 Oufan Zhou · Built with Antigravity\n仅供个人学习与硬件互操作性研究使用")
                        .font(.system(size: 11))
                        .foregroundStyle(Color(white: 0.42))
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .padding(.top, 6)
                        .padding(.bottom, 24)
                }
                .padding(.horizontal, 18)
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct CreditRow: View {
    let role: String
    let enRole: String
    let name: String

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(role)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Text(enRole)
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color(white: 0.48))
            }
            Spacer()
            Text(name)
                .font(.system(size: 14.5, weight: .bold))
                .foregroundStyle(Color(red: 0.04, green: 0.52, blue: 1.0))
        }
    }
}

private struct SpecRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Color(white: 0.6))
            Spacer()
            Text(value)
                .font(.system(size: 12.5, weight: .semibold).monospaced())
                .foregroundStyle(.white)
        }
        .padding(.vertical, 13)
    }
}
