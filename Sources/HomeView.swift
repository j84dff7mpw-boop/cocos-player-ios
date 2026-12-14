import SwiftUI

struct HomeView: View {
    @State private var input = ""
    @State private var target: GameTarget?
    @State private var showInvalidHint = false
    @StateObject private var history = HistoryStore()
    @AppStorage("cocos.defaultOrientation") private var defaultOrientation: Int = OrientationMode.auto.rawValue
    @ObservedObject private var net = NetworkMonitor.shared

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("编辑器预览地址")
                        .font(.headline)
                    HStack(spacing: 6) {
                        Image(systemName: net.iconName)
                            .font(.footnote)
                            .foregroundColor(net.isFakeOnline ? .orange : .secondary)
                        Text("\(net.kindLabel) · \(net.qualityLabel)")
                            .font(.footnote)
                            .foregroundColor(net.isFakeOnline ? .orange : .secondary)
                        Spacer()
                        Button("重新检测") {
                            net.probeNow()
                        }
                        .font(.caption)
                    }
                    TextField("例如 192.168.1.100（默认端口 7456）", text: $input)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .textFieldStyle(.roundedBorder)
                    if showInvalidHint {
                        Text("地址格式不正确，请检查后重试")
                            .font(.footnote)
                            .foregroundColor(.red)
                    }
                    Button {
                        connect(input)
                    } label: {
                        Text("连接")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    if let last = history.items.first {
                        Button {
                            connect(last)
                        } label: {
                            Label("连接上次地址：\(last)", systemImage: "clock.arrow.circlepath")
                                .font(.footnote)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("游戏默认方向")
                                .font(.subheadline)
                            Spacer()
                            Text("进入游戏自动生效")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Picker("游戏默认方向", selection: $defaultOrientation) {
                            ForEach(OrientationMode.allCases) { mode in
                                Text(mode.title).tag(mode.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.top, 4)
                }
                .padding()

                Divider()

                HStack {
                    Text("历史记录")
                        .font(.headline)
                    Spacer()
                    Button("清空") {
                        history.clear()
                    }
                    .font(.footnote)
                }
                .padding(.horizontal)
                .padding(.top, 12)

                if history.items.isEmpty {
                    Spacer()
                    Text("暂无历史记录")
                        .foregroundColor(.secondary)
                    Spacer()
                } else {
                    List {
                        ForEach(history.items, id: \.self) { item in
                            Button {
                                input = item
                            } label: {
                                Text(item)
                                    .foregroundColor(.primary)
                            }
                        }
                    }
                    .listStyle(.plain)
                }

                Text("手机与电脑需在同一局域网，Cocos Creator 预览服务默认端口 7456")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
            }
            .navigationTitle("Cocos 真机调试")
            .onAppear {
                NetworkMonitor.shared.start()
            }
            .fullScreenCover(item: $target) { gameTarget in
                GameView(url: gameTarget.url)
            }
        }
        .navigationViewStyle(.stack)
    }

    private func connect(_ address: String) {
        guard let url = AddressParser.normalize(address) else {
            showInvalidHint = true
            return
        }
        showInvalidHint = false
        history.add(address)
        target = GameTarget(url: url)
    }
}
