import AppKit
import CryptoKit

struct SignedRelease {
    static let repo = "Gojo-World-Clock"
    static let base = "https://github.com/yikison/" + repo + "/releases/"
    let version: String
    let build: Int
    let asset: String
    let size: Int
    let hash: String

    init(_ data: Data) throws {
        let error = URLError(.cannotDecodeContentData)
        let parts = String(decoding:data, as:UTF8.self).trimmingCharacters(in:.whitespacesAndNewlines).components(separatedBy:".")
        let key = try Curve25519.Signing.PublicKey(rawRepresentation:Data(base64Encoded:"5mPTd1yWAfA7hLsMP+/SlgAoaiTO2r02SUmdEp83878=")!)
        guard parts.count == 2, let body = Data(base64Encoded:parts[0]),
              let sig = Data(base64Encoded:parts[1]), key.isValidSignature(sig, for:body) else { throw error }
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

@MainActor final class AppUpdater {
    static let shared = AppUpdater()
    private let defaults = UserDefaults.standard
    private var job: Task<Void,Never>?
    private var manual = false
    private let session = URLSession(configuration:.ephemeral)

    func start() {
        guard !defaults.bool(forKey:"disableUpdateCheck"), Date().timeIntervalSince1970 - defaults.double(forKey:"lastUpdateCheck") > 86400 else { return }
        run()
    }

    func check() {
        manual = true
        if job == nil { run() }
    }

    private func run() {
        job = Task {
            defer { job = nil; manual = false }
            do {
                let url = URL(string:SignedRelease.base+"latest/download/update.txt")!
                let (bytes,response) = try await session.data(for:URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:20))
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                let release = try SignedRelease(bytes)
                defaults.set(Date().timeIntervalSince1970,forKey:"lastUpdateCheck")
                guard let current = Bundle.main.infoDictionary?["CFBundleVersion"] as? String, let number = Int(current) else { throw URLError(.badURL) }
                guard release.build > number else {
                    if manual { _ = ask("已是最新版本","当前构建 " + current) }
                    return
                }
                guard ask("发现新版本 " + release.version,"下载并验证后打开磁盘映像，请将应用拖入 Applications。",download:true) else { return }
                manual = true
                let remote = URL(string:SignedRelease.base+"download/v"+release.version+"/"+release.asset)!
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
        alert.suppressionButton?.title = "关闭启动时自动检查"
        alert.suppressionButton?.state = defaults.bool(forKey:"disableUpdateCheck") ? .on : .off
        let result = alert.runModal()
        defaults.set(alert.suppressionButton?.state == .on,forKey:"disableUpdateCheck")
        return result == .alertFirstButtonReturn
    }
}
