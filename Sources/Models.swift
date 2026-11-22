import Foundation

/// 地址解析：自动补全协议与默认端口（Cocos Creator 预览服务默认 7456）
enum AddressParser {
    static let defaultPort = 7456

    static func normalize(_ raw: String) -> URL? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        if !text.lowercased().hasPrefix("http://"),
           !text.lowercased().hasPrefix("https://") {
            text = "http://" + text
        }
        guard var components = URLComponents(string: text),
              let host = components.host, !host.isEmpty else {
            return nil
        }
        if components.port == nil {
            components.port = defaultPort
        }
        return components.url
    }
}

/// 连接目标
struct GameTarget: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

/// 地址历史记录（最近 8 条）
final class HistoryStore: ObservableObject {
    private static let key = "CocosPlayer.savedAddresses"

    @Published var items: [String] = []

    init() {
        items = UserDefaults.standard.stringArray(forKey: Self.key) ?? []
    }

    func add(_ address: String) {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        items.removeAll { $0 == trimmed }
        items.insert(trimmed, at: 0)
        if items.count > 8 {
            items.removeLast(items.count - 8)
        }
        UserDefaults.standard.set(items, forKey: Self.key)
    }

    func clear() {
        items = []
        UserDefaults.standard.set(items, forKey: Self.key)
    }
}

/// 控制台日志
struct ConsoleEntry: Identifiable {
    let id = UUID()
    let level: String
    let text: String
    let time: Date
}

final class ConsoleModel: ObservableObject {
    @Published var entries: [ConsoleEntry] = []
    private let maxEntries = 500

    func append(level: String, text: String) {
        guard !text.isEmpty else { return }
        entries.append(ConsoleEntry(level: level, text: text, time: Date()))
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
    }

    func clear() {
        entries = []
    }
}

/// 注入游戏页面的控制台采集脚本
enum ConsoleScript {
    static let js = """
    (function () {
        function fmt(args) {
            try {
                return Array.prototype.slice.call(args).map(function (v) {
                    if (v === null) return 'null';
                    if (v === undefined) return 'undefined';
                    if (typeof v === 'object') {
                        try { return JSON.stringify(v); } catch (e) { return String(v); }
                    }
                    return String(v);
                }).join(' ').slice(0, 2000);
            } catch (e) { return ''; }
        }
        function post(level, args) {
            try {
                window.webkit.messageHandlers.console.postMessage({ level: level, text: fmt(args) });
            } catch (e) {}
        }
        ['log', 'info', 'warn', 'error', 'debug'].forEach(function (level) {
            var original = console[level] ? console[level].bind(console) : null;
            console[level] = function () {
                post(level, arguments);
                if (original) original.apply(null, arguments);
            };
        });
        window.addEventListener('error', function (e) {
            post('error', ['[window error] ' + (e.message || '') + ' (' + (e.filename || '') + ':' + (e.lineno || 0) + ')']);
        });
        window.addEventListener('unhandledrejection', function (e) {
            post('error', ['[unhandledrejection] ' + (e.reason || '')]);
        });
    })();
    """
}
