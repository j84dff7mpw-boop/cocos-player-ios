import SwiftUI
import UIKit
import Combine

private struct BarSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

struct GameView: View {
    let url: URL

    @Environment(\.dismiss) private var dismiss
    @StateObject private var console = ConsoleModel()

    @State private var showBar = true
    @State private var showConsole = false
    @State private var progress = 0.0
    @State private var loadError: String?
    @State private var reloadToken = 0

    // 工具条位置（相对默认位置的偏移），持久化保存
    @AppStorage("cocos.barOffsetX") private var barOffsetX: Double = 0
    @AppStorage("cocos.barOffsetY") private var barOffsetY: Double = 0
    // 屏幕常亮
    @AppStorage("cocos.keepAwake") private var keepAwake: Bool = true

    @State private var gestureStart: CGSize?
    @State private var barSize: CGSize = CGSize(width: 260, height: 44)
    @State private var containerSize: CGSize = .zero
    @State private var orientationMode: OrientationMode = .auto
    @AppStorage("cocos.defaultOrientation") private var defaultOrientation: Int = OrientationMode.auto.rawValue

    @ObservedObject private var net = NetworkMonitor.shared
    @State private var netToast: String?
    @State private var lastNetText = ""

    private let topInset: CGFloat = 12

    var body: some View {
        ZStack(alignment: .topLeading) {
            GameWebView(
                url: url,
                console: console,
                onProgress: { progress = $0 },
                onLoadSuccess: { progress = 1.0 },
                onLoadFailed: { loadError = $0 }
            )
            .id(reloadToken)
            .ignoresSafeArea()

            floatingBar
                .background(
                    GeometryReader { g in
                        Color.clear.preference(key: BarSizeKey.self, value: g.size)
                    }
                )
                .position(
                    x: containerSize.width / 2 + CGFloat(barOffsetX),
                    y: topInset + barSize.height / 2 + CGFloat(barOffsetY)
                )
                .simultaneousGesture(dragGesture)
                .onTapGesture(count: 2) { resetBarPosition() }

            if let error = loadError {
                errorOverlay(error)
            }
        }
        .background(
            GeometryReader { g in
                Color.clear
                    .onAppear { containerSize = g.size }
                    .onChange(of: g.size) { newValue in
                        containerSize = newValue
                        clampBar()
                    }
            }
        )
        .onPreferenceChange(BarSizeKey.self) { newValue in
            barSize = newValue
            clampBar()
        }
        .sheet(isPresented: $showConsole) {
            ConsoleView(model: console)
        }
        .overlay(alignment: .top) {
            if let toast = netToast {
                Text(toast)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.14)))
                    .padding(.top, 64)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NetworkMonitor.didChange)) { note in
            let text = (note.userInfo?["text"] as? String) ?? ""
            guard !text.isEmpty, text != lastNetText else { return }
            lastNetText = text
            console.append(level: "info", text: "[network] \(text) · \(net.kindLabel)/\(net.qualityLabel)")
            withAnimation { netToast = text }
            let current = text
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                if netToast == current {
                    withAnimation { netToast = nil }
                }
            }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = keepAwake
            NetworkMonitor.shared.editorURL = url
            NetworkMonitor.shared.start()
            NetworkMonitor.shared.probeNow()
            // 优先用该地址上次选择的方向，其次用主页设置的默认方向
            let stored = OrientationStore.shared.mode(for: url.absoluteString)
                ?? OrientationMode(rawValue: defaultOrientation)
                ?? .auto
            applyOrientation(stored, remember: false)
        }
        .onChange(of: keepAwake) { newValue in
            UIApplication.shared.isIdleTimerDisabled = newValue
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            OrientationManager.shared.set(.allButUpsideDown)
        }
    }

    // MARK: - 可拖动工具条

    private var floatingBar: some View {
        Group {
            if showBar {
                HStack(spacing: 13) {
                    Image(systemName: "circle.grid.2x2.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(url.host ?? url.absoluteString)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        if progress < 1 {
                            ProgressView(value: progress)
                                .progressViewStyle(.linear)
                                .frame(width: 54)
                        }
                    }
                    .frame(width: 56, alignment: .leading)

                    Button {
                        reloadToken += 1
                        progress = 0
                        loadError = nil
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }

                    Button {
                        showConsole = true
                    } label: {
                        Image(systemName: "terminal")
                    }

                    Button {
                        cycleOrientation()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: orientationIcon)
                            Text(orientationLabel)
                                .font(.system(size: 10, weight: .semibold))
                        }
                    }

                    Button {
                        NetworkMonitor.shared.probeNow()
                    } label: {
                        Image(systemName: net.iconName)
                    }

                    Button {
                        keepAwake.toggle()
                    } label: {
                        Image(systemName: keepAwake ? "sun.max.fill" : "sun.max")
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { showBar = false }
                    } label: {
                        Image(systemName: "chevron.up")
                    }
                }
                .font(.system(size: 15, weight: .semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14)))
            } else {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showBar = true }
                } label: {
                    Image(systemName: "circle.grid.2x2.fill")
                        .font(.system(size: 15))
                        .frame(width: 26, height: 22)
                }
                .padding(9)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.14)))
            }
        }
        .foregroundColor(.primary)
        .shadow(color: .black.opacity(0.28), radius: 8, y: 3)
        .padding(.horizontal, 8)   // 避免贴边裁切
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                if gestureStart == nil {
                    gestureStart = CGSize(width: CGFloat(barOffsetX), height: CGFloat(barOffsetY))
                }
                guard let start = gestureStart else { return }
                barOffsetX = Double(start.width + value.translation.width)
                barOffsetY = Double(start.height + value.translation.height)
            }
            .onEnded { _ in
                gestureStart = nil
                clampBar()
            }
    }

    /// 把工具条限制在屏幕范围内
    private func clampBar() {
        guard containerSize.width > 0, containerSize.height > 0 else { return }
        let centerX = containerSize.width / 2
        let centerY = topInset + barSize.height / 2
        let halfW = barSize.width / 2 + 4
        let halfH = barSize.height / 2 + 4

        let minX = halfW - centerX
        let maxX = containerSize.width - halfW - centerX
        let minY = halfH - centerY
        let maxY = containerSize.height - halfH - centerY

        if minX <= maxX {
            barOffsetX = Double(min(max(CGFloat(barOffsetX), minX), maxX))
        } else {
            barOffsetX = 0
        }
        if minY <= maxY {
            barOffsetY = Double(min(max(CGFloat(barOffsetY), minY), maxY))
        } else {
            barOffsetY = 0
        }
    }

    private func resetBarPosition() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            barOffsetX = 0
            barOffsetY = 0
        }
    }

    // MARK: - 方向

    private var orientationIcon: String { orientationMode.icon }

    private var orientationLabel: String { orientationMode.title }

    private func cycleOrientation() {
        let next: OrientationMode
        switch orientationMode {
        case .auto: next = .landscape
        case .landscape: next = .portrait
        case .portrait: next = .auto
        }
        applyOrientation(next, remember: true)
    }

    private func applyOrientation(_ mode: OrientationMode, remember: Bool) {
        orientationMode = mode
        if remember {
            OrientationStore.shared.save(mode, for: url.absoluteString)
        }
        OrientationManager.shared.set(mode.mask)
    }

    // MARK: - 错误提示

    private func errorOverlay(_ message: String) -> some View {
        ZStack {
            Color.black.opacity(0.78).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 44))
                Text("连接失败")
                    .font(.headline)
                Text(message)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                HStack(spacing: 16) {
                    Button("重试") {
                        loadError = nil
                        progress = 0
                        reloadToken += 1
                    }
                    .buttonStyle(.borderedProminent)
                    Button("返回") {
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}