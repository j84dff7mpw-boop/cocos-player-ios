import SwiftUI

struct GameView: View {
    let url: URL

    @Environment(\.dismiss) private var dismiss
    @StateObject private var console = ConsoleModel()
    @State private var showBar = true
    @State private var showConsole = false
    @State private var progress = 0.0
    @State private var loadError: String?
    @State private var reloadToken = 0

    var body: some View {
        ZStack {
            GameWebView(
                url: url,
                console: console,
                onProgress: { progress = $0 },
                onLoadSuccess: { progress = 1.0 },
                onLoadFailed: { loadError = $0 }
            )
            .id(reloadToken)
            .ignoresSafeArea()

            VStack {
                if showBar {
                    topBar
                } else {
                    HStack {
                        Spacer()
                        Button {
                            showBar = true
                        } label: {
                            Image(systemName: "line.3.horizontal")
                                .font(.headline)
                                .padding(10)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .padding(.trailing, 12)
                    }
                }
                Spacer()
            }

            if let error = loadError {
                errorOverlay(error)
            }
        }
        .sheet(isPresented: $showConsole) {
            ConsoleView(model: console)
        }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(url.host ?? url.absoluteString)
                    .font(.footnote)
                    .lineLimit(1)
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .opacity(progress >= 1 ? 0 : 1)
            }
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
                showBar = false
            } label: {
                Image(systemName: "chevron.up")
            }
        }
        .font(.title3)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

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
    }
}
