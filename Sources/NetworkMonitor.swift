import Foundation
import Network
import CoreTelephony
import UIKit

/// 网络状态监听
/// - 接口类型：WiFi / 蜂窝 / 有线 / 无网络
/// - 蜂窝制式：4G / 5G / 3G / 2G（制式变化会单独触发事件）
/// - 真实连通性：区分「能上网」「仅局域网」「连上但上不了网」
final class NetworkMonitor: NSObject, ObservableObject {
    static let shared = NetworkMonitor()
    /// 状态变化时广播，userInfo["text"] 为中文描述，userInfo["json"] 为结构化快照
    static let didChange = Notification.Name("cocos.network.didChange")

    enum Kind: String {
        case offline, wifi, cellular, wired, other
    }

    @Published private(set) var kind: Kind = .other
    @Published private(set) var radio: String = ""
    @Published private(set) var isExpensive: Bool = false
    @Published private(set) var publicReachable: Bool?
    @Published private(set) var editorReachable: Bool?
    @Published private(set) var lastUpdated = Date()

    /// 当前调试的编辑器地址，用于判断能不能连上编辑器
    var editorURL: URL?

    private let monitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "cocos.network.monitor")
    private let telephony = CTTelephonyNetworkInfo()
    private var probeTimer: Timer?
    private var lastProbeAt = Date.distantPast
    private var started = false

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 6
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    private override init() {
        super.init()
    }

    // MARK: - 启停

    func start() {
        guard !started else { return }
        started = true

        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let kind: Kind
            if path.status == .satisfied {
                if path.usesInterfaceType(.wifi) {
                    kind = .wifi
                } else if path.usesInterfaceType(.cellular) {
                    kind = .cellular
                } else if path.usesInterfaceType(.wiredEthernet) {
                    kind = .wired
                } else {
                    kind = .other
                }
            } else {
                kind = .offline
            }
            let radio = self.currentRadio()
            let expensive = path.isExpensive

            DispatchQueue.main.async {
                self.kind = kind
                self.radio = radio
                self.isExpensive = expensive
                self.lastUpdated = Date()
                if kind == .offline {
                    self.publicReachable = false
                    self.editorReachable = self.editorURL == nil ? nil : false
                    self.publish()
                } else {
                    self.probe(force: true)
                }
            }
        }
        monitor.start(queue: monitorQueue)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(radioTechnologyChanged),
            name: NSNotification.Name.CTRadioAccessTechnologyDidChange,
            object: nil
        )

        probeTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.probe(force: false)
        }
        // 从后台回到前台时立即重测，避免状态过期
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        probe(force: true)
    }

    @objc private func appDidBecomeActive() {
        probe(force: true)
    }

    func probeNow() {
        probe(force: true)
    }

    @objc private func radioTechnologyChanged() {
        let radio = currentRadio()
        DispatchQueue.main.async {
            self.radio = radio
            self.lastUpdated = Date()
            self.publish()
        }
    }

    // MARK: - 蜂窝制式

    private func currentRadio() -> String {
        guard let map = telephony.serviceCurrentRadioAccessTechnology,
              let tech = map.values.first else { return "" }
        switch tech {
        case CTRadioAccessTechnologyNR, CTRadioAccessTechnologyNRNSA:
            return "5G"
        case CTRadioAccessTechnologyLTE:
            return "4G"
        case CTRadioAccessTechnologyWCDMA,
             CTRadioAccessTechnologyHSDPA,
             CTRadioAccessTechnologyHSUPA,
             CTRadioAccessTechnologyCDMAEVDORev0,
             CTRadioAccessTechnologyCDMAEVDORevA,
             CTRadioAccessTechnologyCDMAEVDORevB,
             CTRadioAccessTechnologyeHRPD:
            return "3G"
        case CTRadioAccessTechnologyEdge,
             CTRadioAccessTechnologyGPRS,
             CTRadioAccessTechnologyCDMA1x:
            return "2G"
        default:
            return ""
        }
    }

    // MARK: - 真实连通性探测

    private func probe(force: Bool) {
        guard kind != .offline else { return }
        let now = Date()
        if !force, now.timeIntervalSince(lastProbeAt) < 10 { return }
        lastProbeAt = now

        let group = DispatchGroup()
        var publicResult: Bool?
        var editorResult: Bool?

        group.enter()
        check(URL(string: "http://captive.apple.com/hotspot-detect.html")) { ok in
            publicResult = ok
            group.leave()
        }

        if let editor = editorURL {
            group.enter()
            check(editor) { ok in
                editorResult = ok
                group.leave()
            }
        }

        group.notify(queue: .main) {
            self.publicReachable = publicResult
            if self.editorURL != nil {
                self.editorReachable = editorResult
            }
            self.lastUpdated = Date()
            self.publish()
        }
    }

    /// 拿到任何 HTTP 响应即视为「通」（4xx/5xx 也算通）
    private func check(_ url: URL?, completion: @escaping (Bool) -> Void) {
        guard let url else {
            completion(false)
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 4
        session.dataTask(with: request) { _, response, _ in
            completion((response as? HTTPURLResponse) != nil)
        }.resume()
    }

    // MARK: - 展示文案

    var kindLabel: String {
        switch kind {
        case .offline: return "无网络"
        case .wifi: return "WiFi"
        case .cellular: return radio.isEmpty ? "蜂窝" : "蜂窝 \(radio)"
        case .wired: return "有线"
        case .other: return "其他网络"
        }
    }

    var qualityLabel: String {
        if kind == .offline { return "已断开" }
        if publicReachable == true { return "可上网" }
        if publicReachable == false {
            if editorReachable == true { return "仅局域网" }
            return "连上但上不了网"
        }
        return "检测中"
    }

    /// 有信号、但外网与编辑器都连不上
    var isFakeOnline: Bool {
        kind != .offline && publicReachable == false && editorReachable != true
    }

    var iconName: String {
        switch kind {
        case .offline: return "wifi.slash"
        case .wifi: return publicReachable == false ? "wifi" : "wifi"
        case .cellular: return "antenna.radiowaves.left.and.right"
        case .wired: return "link"
        case .other: return "network"
        }
    }

    private func summaryText() -> String {
        if kind == .offline { return "网络已断开" }
        if isFakeOnline { return "\(kindLabel) 已连接，但无法访问外网" }
        if publicReachable == false && editorReachable == true {
            return "\(kindLabel) 仅能访问局域网"
        }
        if publicReachable == true { return "网络正常（\(kindLabel)）" }
        return "网络状态更新（\(kindLabel)）"
    }

    /// 供 JS 注入使用的结构化快照
    func payload() -> [String: Any] {
        var dict: [String: Any] = [
            "kind": kind.rawValue,
            "kindLabel": kindLabel,
            "radio": radio,
            "quality": qualityLabel,
            "fakeOnline": isFakeOnline,
            "expensive": isExpensive,
            "timestamp": Int(Date().timeIntervalSince1970 * 1000)
        ]
        if let value = publicReachable {
            dict["publicReachable"] = value
        }
        if let value = editorReachable {
            dict["editorReachable"] = value
        }
        return dict
    }

    private func publish() {
        var info: [String: Any] = ["text": summaryText(), "kind": kind.rawValue]
        if let data = try? JSONSerialization.data(withJSONObject: payload()),
           let json = String(data: data, encoding: .utf8) {
            info["json"] = json
        }
        NotificationCenter.default.post(name: Self.didChange, object: nil, userInfo: info)
    }
}