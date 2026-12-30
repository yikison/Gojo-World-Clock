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
    private var automatic: Bool { !defaults.bool(forKey: "disableUpdateCheck") }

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

    private func fetch(_ url: URL) async throws -> Data {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    private func run(manually: Bool = false) {
        guard manually || (automatic && online != false) else { return }
        if manually { manual = true }
        guard job == nil else { return }
        recovery?.cancel()
        lastAttempt = Date()
        job = Task {
            defer { job = nil; manual = false }
            do {
                let url = URL(string:SignedRelease.base+"latest/download/update.txt")!
                let release = try SignedRelease(await fetch(url))
                guard let current = Bundle.main.infoDictionary?["CFBundleVersion"] as? String, let number = Int(current) else { throw URLError(.badURL) }
                guard release.build > number else {
                    if manual { _ = ask("已是最新版本","当前构建 " + current) }
                    return
                }
                let lastPrompt = defaults.double(forKey: "lastUpdatePrompt")
                let elapsed = Date().timeIntervalSince1970 - lastPrompt
                if !manual, defaults.integer(forKey: "promptedBuild") == release.build,
                   (0..<86400).contains(elapsed) { return }
                var detail = "下载并验证后打开磁盘映像，请将应用拖入 Applications。"
                if let raw = try? await fetch(release.downloadURL("notes.txt")),
                   let notes = try? release.notes(raw) {
                    detail = notes.changes.map { "• " + $0 }.joined(separator: "\n") + "\n\n" + detail
                }
                defaults.set(release.build, forKey: "promptedBuild")
                defaults.set(Date().timeIntervalSince1970, forKey: "lastUpdatePrompt")
                guard ask("发现新版本 " + release.version, detail, download: true) else { return }
                manual = true
                let remote = release.downloadURL(release.asset)
                let transfer = Task { try await session.download(from:remote) }
                let panel = NSAlert()
                panel.messageText = "正在下载并验证 " + release.version
                panel.addButton(withTitle:"取消")
                panel.buttons[0].target = self
                panel.buttons[0].action = #selector(cancel)
                panel.window.center()
                panel.window.makeKeyAndOrderFront(nil)
                defer { panel.window.orderOut(nil) }
                let (temp,result) = try await withTaskCancellationHandler(operation:{ try await transfer.value },onCancel:{ transfer.cancel() })
                guard (result as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                try await Task.detached { try release.verify(temp) }.value
                try Task.checkCancellation()
                let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
                let file = dir.appendingPathComponent(release.asset)
                try FileManager.default.moveItem(at:temp,to:file)
                guard NSWorkspace.shared.open(file) else { throw URLError(.cannotOpenFile) }
            } catch {
                if manual && !Task.isCancelled { _ = ask("更新未完成","请检查网络后重试。无法通过验证的安装包不会打开。") }
            }
        }
    }

    @objc private func cancel() { job?.cancel() }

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
