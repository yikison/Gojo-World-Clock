import AppKit
import CryptoKit
import Network

struct SignedRelease {
    static let repo = "Gojo-World-Clock"
    static let base = "https://github.com/yikison/" + repo + "/releases/"
    let version: String
    let build: Int
    let asset: String
    let size: Int
    let hash: String

    func downloadURL(_ name: String) -> URL {
        URL(string: Self.base + "download/v" + version + "/" + name)!
    }

    private static func verifiedBody(_ data: Data) throws -> Data {
        let error = URLError(.cannotDecodeContentData)
        let parts = String(decoding:data, as:UTF8.self).trimmingCharacters(in:.whitespacesAndNewlines).components(separatedBy:".")
        let key = try Curve25519.Signing.PublicKey(rawRepresentation:Data(base64Encoded:"5mPTd1yWAfA7hLsMP+/SlgAoaiTO2r02SUmdEp83878=")!)
        guard parts.count == 2, let body = Data(base64Encoded:parts[0]),
              let sig = Data(base64Encoded:parts[1]), key.isValidSignature(sig, for:body) else { throw error }
        return body
    }

    struct Notes: Decodable {
        let version: String
        let build: Int
        let title: String
        let changes: [String]
    }

    func notes(_ data: Data) throws -> Notes {
        let body = try Self.verifiedBody(data)
        guard String(data: body, encoding: .utf8) != nil,
              let value = try? JSONDecoder().decode(Notes.self, from: body),
              value.version == version, value.build == build, !value.changes.isEmpty,
              ([value.title] + value.changes).allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        else { throw URLError(.cannotDecodeContentData) }
        return value
    }

    init(_ data: Data) throws {
        let error = URLError(.cannotDecodeContentData)
        let body = try Self.verifiedBody(data)
        let f = String(decoding:body,as:UTF8.self).components(separatedBy:"\n")
        guard f.count == 5, let number = Int(f[2]), let length = Int(f[3]), length > 0,
              f[1].range(of:#"^[0-9]+\.[0-9]+\.[0-9]+$"#,options:.regularExpression) != nil,
              f[0] == Self.repo + "-" + f[1] + "-arm64.dmg" else { throw error }
        (asset,version,build,size,hash) = (f[0],f[1],number,length,f[4])
    }

    func verify(_ file: URL) throws {
        guard try file.resourceValues(forKeys:[.fileSizeKey]).fileSize == size else { throw URLError(.badServerResponse) }
        let handle = try FileHandle(forReadingFrom:file)
        defer { try? handle.close() }
        var digest = SHA256()
        while let bytes = try handle.read(upToCount:1048576), !bytes.isEmpty { digest.update(data:bytes) }
        guard Data(digest.finalize()).base64EncodedString() == hash else { throw URLError(.cannotDecodeContentData) }
    }
}

enum UpdateState {
    case idle, checking, current(String), available(String, String), downloading, ready, failed(String)
}

@MainActor final class AppUpdater: NSObject {
    static let shared = AppUpdater()
    private let defaults = UserDefaults.standard
    private var job: Task<Void,Never>?
    private var manual = false
    private let session = URLSession(configuration:.ephemeral)

    private let monitor = NWPathMonitor()
    private var online: Bool?
    private var timer: Timer?
    private var recovery: Task<Void, Never>?
    private var lastAttempt = Date.distantPast
    var onChange: ((UpdateState) -> Void)?
    private(set) var state: UpdateState = .idle { didSet { onChange?(state) } }
    private var offer: (release: SignedRelease, detail: String)?
    private var prompting = false
    var downloadNotes: (version:String, detail:String)? {
        offer.map { ($0.release.version, $0.detail) }
    }
    private var readyAt = Date.distantPast
    private var usedCache = false
    private var progress: NSAlert?
    var automatic: Bool {
        get { !defaults.bool(forKey: "disableUpdateCheck") }
        set {
            guard newValue != automatic else { return }
            defaults.set(!newValue, forKey: "disableUpdateCheck")
            recovery?.cancel()
            if newValue { run() }
            else if !manual { cancel() }
        }
    }

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.run() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke(_:)),
            name: NSWorkspace.didWakeNotification, object: nil)
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            DispatchQueue.main.async {
                if self?.online == false && connected { self?.scheduleRecovery() }
                self?.online = connected
            }
        }
        monitor.start(queue: DispatchQueue(label: "clock.updates"))
        run()
    }

    @objc private func woke(_ notification: Notification) { scheduleRecovery() }

    private func scheduleRecovery() {
        guard automatic else { return }
        recovery?.cancel()
        let delay = max(5, min(900, 900 + lastAttempt.timeIntervalSinceNow))
        recovery = Task {
            try? await Task.sleep(nanoseconds: UInt64(delay * 1e9))
            guard !Task.isCancelled, online != false else { return }
            run()
        }
    }

    func check() { run(manually: true) }

    @objc func cancel() {
        guard let job else { return }
        job.cancel()
        self.job = nil
        progress?.window.orderOut(nil)
        progress = nil
        if case .downloading = state, let offer {
            state = .available(offer.release.version, offer.detail)
        } else {
            state = .idle
        }
    }

    private static func fetch(_ url: URL, session: URLSession) async throws -> Data {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 512 * 1024
        else { throw URLError(.badServerResponse) }
        return data
    }

    // Only race small metadata. The API tag is a routing hint, never a version decision.
    private static func latest(_ session: URLSession) async throws -> Data {
        try await withThrowingTaskGroup(of: Data?.self) { group in
            for useAPI in [false, true] {
                group.addTask {
                    do {
                        var path = "latest/download/update.txt"
                        var tag: String?
                        if useAPI {
                            struct Metadata: Decodable { let tag_name: String }
                            let url = URL(string: "https://api.github.com/repos/yikison/Gojo-World-Clock/releases/latest")!
                            let api = try await fetch(url, session: session)
                            let name = try JSONDecoder().decode(Metadata.self, from: api).tag_name
                            guard name.wholeMatch(of: #/v[0-9]+\.[0-9]+\.[0-9]+/#) != nil else { return nil }
                            tag = name
                            path = "download/" + name + "/update.txt"
                        }
                        try Task.checkCancellation()
                        let data = try await fetch(URL(string: SignedRelease.base + path)!, session: session)
                        let signed = try SignedRelease(data)
                        guard tag == nil || tag == "v" + signed.version else { return nil }
                        return data
                    } catch { return nil }
                }
            }
            group.addTask {
                try await Task.sleep(nanoseconds: 12_000_000_000)
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            for _ in 0..<2 {
                if let result = try await group.next() ?? nil { return result }
            }
            throw URLError(.badServerResponse)
        }
    }

    private func run(manually: Bool = false) {
        guard manually || (automatic && online != false) else { return }
        guard !prompting else { return }
        if !manually {
            if case .ready = state, Date().timeIntervalSince(readyAt) < 6 * 3600 { return }
            if case .available = state, onChange != nil { return }
        }
        if job != nil {
            if manually { manual = true; usedCache = true }
            return
        }
        manual = manually
        recovery?.cancel()
        lastAttempt = Date()
        offer = nil
        let age = lastAttempt.timeIntervalSince1970 - defaults.double(forKey: "verifiedUpdateTime")
        let cached = manually && !usedCache && (0..<300).contains(age) ? defaults.data(forKey: "verifiedUpdate") : nil
        usedCache = manually
        job = Task {
            do {
                try Task.checkCancellation()
                let latest: SignedRelease
                if let cached, let signed = try? SignedRelease(cached) {
                    latest = signed
                } else {
                    let data = try await Self.latest(session)
                    try Task.checkCancellation()
                    latest = try SignedRelease(data)
                    defaults.set(data, forKey: "verifiedUpdate")
                    defaults.set(Date().timeIntervalSince1970, forKey: "verifiedUpdateTime")
                }
                try Task.checkCancellation()
                guard let current = Bundle.main.infoDictionary?["CFBundleVersion"] as? String,
                      let number = Int(current) else { throw URLError(.badURL) }
                let suite = Bundle.main.bundleURL.deletingLastPathComponent().lastPathComponent == "Helpers"
                guard latest.build > number else {
                    job = nil
                    state = .current(latest.build < number
                        ? (suite ? "套件版本" : "本机版本") + "高于公开版 " + latest.version
                        : "已是最新版本")
                    return
                }
                let notes: SignedRelease.Notes
                if let raw = defaults.data(forKey: "verifiedNotes"), let value = try? latest.notes(raw) {
                    notes = value
                } else {
                    let raw = try await Self.fetch(latest.downloadURL("notes.txt"), session: session)
                    try Task.checkCancellation()
                    notes = try latest.notes(raw)
                    defaults.set(raw, forKey: "verifiedNotes")
                }
                let suffix = suite
                    ? "这是独立版，不会替换桌面组件中的时钟。请勿同时运行两个版本。"
                    : "下载后退出旧版，将新版本拖入「应用程序」替换。"
                let detail = notes.changes.map { "• " + $0 }.joined(separator: "\n") + "\n\n" + suffix
                let prompt = !manual && onChange == nil
                offer = (latest, detail)
                job = nil
                state = .available(latest.version, detail)
                guard prompt else { return }
                let elapsed = Date().timeIntervalSince1970 - defaults.double(forKey: "lastUpdatePrompt")
                if defaults.integer(forKey: "promptedBuild") == latest.build, (0..<86400).contains(elapsed) { return }
                defaults.set(latest.build, forKey: "promptedBuild")
                defaults.set(Date().timeIntervalSince1970, forKey: "lastUpdatePrompt")
                prompting = true
                let accepted = ask("发现新版本 " + latest.version, detail, download: true)
                prompting = false
                if accepted { download(showProgress: true) }
            } catch {
                guard !Task.isCancelled else { return }
                job = nil
                usedCache = true
                state = .failed("无法获取或验证更新信息，请检查网络后重试。")
            }
        }
        state = .checking
    }

    func download() { download(showProgress: false) }

    private func download(showProgress: Bool) {
        guard job == nil, !prompting, case .available = state, let release = offer?.release else { return }
        recovery?.cancel()
        manual = true
        if showProgress {
            let panel = NSAlert()
            panel.messageText = "正在下载并验证 " + release.version
            panel.addButton(withTitle: "取消")
            panel.buttons[0].target = self
            panel.buttons[0].action = #selector(cancel)
            panel.window.center()
            panel.window.makeKeyAndOrderFront(nil)
            progress = panel
        }
        job = Task {
            let manager = FileManager.default
            let dir = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            let file = dir.appendingPathComponent(release.asset)
            do {
                try Task.checkCancellation()
                let (temp, response) = try await session.download(from: release.downloadURL(release.asset))
                try Task.checkCancellation()
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                try manager.createDirectory(at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
                try manager.moveItem(at: temp, to: file)
                try await Task.detached { try release.verify(file) }.value
                try Task.checkCancellation()
                guard NSWorkspace.shared.open(file) else { throw URLError(.cannotOpenFile) }
                readyAt = Date()
                finishDownload(.ready)
            } catch {
                try? manager.removeItem(at: dir)
                guard !Task.isCancelled else { return }
                let message = "下载或验证失败，未打开安装包。请检查网络后重试。"
                finishDownload(.failed(message))
                if showProgress && onChange == nil { _ = ask("更新未完成", message) }
            }
        }
        state = .downloading
    }

    private func finishDownload(_ result: UpdateState) {
        progress?.window.orderOut(nil)
        progress = nil
        job = nil
        state = result
    }

    private func ask(_ title:String,_ detail:String,download:Bool = false) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.addButton(withTitle:download ? "下载更新" : "好")
        if download { alert.addButton(withTitle:"稍后") }
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "关闭自动检查更新"
        alert.suppressionButton?.state = defaults.bool(forKey:"disableUpdateCheck") ? .on : .off
        let result = alert.runModal()
        defaults.set(alert.suppressionButton?.state == .on,forKey:"disableUpdateCheck")
        return result == .alertFirstButtonReturn
    }
}
