import Cocoa

final class ClockAbout: NSPanel, NSWindowDelegate {
    fileprivate static var current: ClockAbout?
    func windowWillClose(_ notification:Notification) {
        detach()
    }
    private static var summary:String {
        switch W.ui {
        case "zh-Hans": return "同时查看多座城市的当地时间、天气和节日。"
        case "zh-Hant": return "同時查看多座城市的當地時間、天氣和節日。"
        case "pt-BR": return "Hora local, clima e feriados em várias cidades."
        case "ja": return "複数の都市の現地時刻、天気、祝日をまとめて確認。"
        case "ko": return "여러 도시의 현지 시간, 날씨와 공휴일을 한눈에 확인하세요."
        case "fr": return "Heure locale, météo et jours fériés de plusieurs villes."
        case "de": return "Ortszeit, Wetter und Feiertage in mehreren Städten."
        case "es": return "Hora local, clima y festivos de varias ciudades."
        case "it": return "Ora locale, meteo e festività di più città."
        case "ru": return "Местное время, погода и праздники в разных городах."
        case "ar": return "التوقيت المحلي والطقس والعطلات في مدن متعددة."
        default: return "Local time, weather and holidays across cities."
        }
    }
    static let version = Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "—"
    private static var name: String { "Gojo " + W.t("世界时钟") }
    private static var labels: (about:String, changes:String, history:String, check:String) {
        switch W.ui {
        case "zh-Hans": return ("关于","本次更新","完整日志","检查更新")
        case "zh-Hant": return ("關於","本次更新","完整記錄","檢查更新")
        case "pt-BR": return ("Sobre","Novidades","Histórico","Buscar atualizações")
        case "ja": return ("基本情報","今回の変更点","変更履歴","更新を確認")
        case "ko": return ("정보","새로운 기능","변경 내역","업데이트 확인")
        case "fr": return ("À propos de","Nouveautés","Historique","Vérifier les mises à jour")
        case "de": return ("Über","Neu in dieser Version","Verlauf","Updates suchen")
        case "es": return ("Acerca de","Novedades","Historial","Buscar actualizaciones")
        case "it": return ("Informazioni su","Novità","Cronologia","Cerca aggiornamenti")
        case "ru": return ("О программе","Что нового","История","Проверить обновления")
        case "ar": return ("حول","ما الجديد","السجل","تحقق من التحديثات")
        default: return ("About","What’s new","Full history","Check for updates")
        }
    }
    static var checkTitle: String { labels.check + "…" }
    static var menuTitle: String { "\(labels.about) \(name)  \(version)" }

    static func latest(_ text:String) -> String {
        var found=false, body=[String]()
        for line in text.components(separatedBy:.newlines) {
            let clean=line.trimmingCharacters(in:.whitespaces.union(CharacterSet(charactersIn:"#")))
            if clean.range(of:#"^[vV]?\d+\.\d+\.\d+\b"#,options:.regularExpression) != nil {
                if found { break }
                found=true
            } else if found && !clean.isEmpty { body.append(clean) }
        }
        return body.joined(separator:"\n")
    }

    private static var automaticLabel:String {
        ["zh-Hans":"自动下载并安装更新","zh-Hant":"自動下載並安裝更新","pt-BR":"Instalar atualizações automaticamente","ja":"アップデートを自動インストール","ko":"업데이트 자동 설치","fr":"Installer les mises à jour automatiquement","de":"Updates automatisch installieren","es":"Instalar actualizaciones automáticamente","it":"Installa aggiornamenti automaticamente","ru":"Автоустановка обновлений","ar":"تثبيت التحديثات تلقائيًا"][W.ui] ?? "Install updates automatically"
    }

    private let fullLog:String
    private var readingHistory=false
    private let history=NSButton()
    private var updateControls=[NSView]()
    private let updater=AppUpdater.shared
    private let versionField=NSTextField(labelWithString:"")
    private let automatic=NSSwitch()
    private let actionButton=NSButton()
    private let status=NSTextField(wrappingLabelWithString:"")
    private let symbol=NSImageView()
    private let heading=NSTextField(labelWithString:"")
    private let notes=NSTextField(wrappingLabelWithString:"")
    private let scroll=NSScrollView()
    private let installedNotes:String
    private let buildLabel:String

    init(_ owner:ClockController) {
        let text=Bundle.main.url(forResource:"更新日志",withExtension:"txt").flatMap { try? String(contentsOf:$0,encoding:.utf8) }
        fullLog=text ?? ""
        installedNotes=Self.latest(fullLog)
        let build=Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? ""
        buildLabel=Self.version + (build.isEmpty ? "" : " (\(build))")
        super.init(contentRect:NSRect(x:0,y:0,width:480,height:416),styleMask:[.titled,.closable,.nonactivatingPanel],backing:.buffered,defer:true)
        delegate=self
        isReleasedWhenClosed=false
        isFloatingPanel=true
        hidesOnDeactivate=false
        title=Self.menuTitle
        titleVisibility = .hidden
        titlebarAppearsTransparent=true
        let root=contentView!
        func put(_ v:NSView,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat) {
            v.frame=NSRect(x:x,y:y,width:w,height:h)
            root.addSubview(v)
        }
        let icon=NSImageView(image:NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        put(icon,20,333,80,80)
        let name=NSTextField(labelWithString:Self.name)
        name.font = .systemFont(ofSize:21,weight:.semibold)
        put(name,112,375,342,29)
        let summary=NSTextField(wrappingLabelWithString:Self.summary)
        summary.font = .systemFont(ofSize:13)
        summary.textColor = .secondaryLabelColor
        put(summary,112,337,342,36)

        let group=NSBox()
        group.boxType = .custom
        group.titlePosition = .noTitle
        group.cornerRadius=14
        group.borderWidth=1
        group.borderColor = .separatorColor
        group.fillColor = NSColor(name:nil) { appearance in
            appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua
                ? NSColor(srgbRed:0.13,green:0.17,blue:0.23,alpha:1)
                : NSColor(srgbRed:0.97,green:0.985,blue:1,alpha:1)
        }
        put(group,24,214,432,108)
        let divider=NSBox()
        divider.boxType = .separator
        put(divider,40,263,400,1)
        put(symbol,40,281,22,22)
        status.font = .systemFont(ofSize:13,weight:.medium)
        put(status,71,282,252,20)
        actionButton.target=self
        actionButton.action = #selector(checkTapped)
        actionButton.bezelStyle = .rounded
        actionButton.controlSize = .large
        put(actionButton,330,273,112,38)
        let label=NSTextField(labelWithString:Self.automaticLabel)
        put(label,40,228,350,20)
        automatic.target=self
        automatic.action = #selector(changeAutomatic)
        automatic.setAccessibilityLabel(label.stringValue)
        automatic.sizeToFit()
        put(automatic,440-automatic.frame.width,238-automatic.frame.height/2,automatic.frame.width,automatic.frame.height)

        heading.font = .systemFont(ofSize:14,weight:.semibold)
        put(heading,24,170,280,22)
        updateControls=[group,divider,symbol,status,actionButton,label,automatic]
        history.target=self
        history.action = #selector(historyTapped)
        history.title=Self.labels.history
        history.isHidden=fullLog.isEmpty
        history.isBordered=false
        history.contentTintColor = .linkColor
        let length=history.fittingSize.width+8
        put(history,460-length,168,length,28)
        scroll.drawsBackground=false
        scroll.hasVerticalScroller=true
        scroll.autohidesScrollers=true
        put(scroll,24,68,432,98)
        notes.font = .systemFont(ofSize:13)
        notes.isSelectable=true
        scroll.documentView=notes
        let done=NSButton(title:W.t("完成"),target:self,action:#selector(dismissAbout))
        let doneWidth=max(84,done.fittingSize.width)
        put(done,460-doneWidth,16,doneWidth,32)
        versionField.stringValue=buildLabel
        versionField.font = .monospacedDigitSystemFont(ofSize:12,weight:.medium)
        versionField.textColor = .secondaryLabelColor
        put(versionField,24,22,250,18)
        render()
    }

    private func render() {
        automatic.state=updater.automatic ? .on : .off
        let names=["zh-Hans":"软件更新","zh-Hant":"軟體更新","pt-BR":"Atualização","ja":"ソフトウェア更新","ko":"소프트웨어 업데이트","fr":"Mise à jour","de":"Softwareupdate","es":"Actualización","it":"Aggiornamento","ru":"Обновление","ar":"تحديث البرنامج"]
        let message=names[W.ui] ?? "Software update", action=Self.labels.check
        let image="arrow.triangle.2.circlepath.circle.fill", color=NSColor.systemBlue
        symbol.image=NSImage(systemSymbolName:image,accessibilityDescription:nil)?
            .withSymbolConfiguration(.init(pointSize:17,weight:.medium))
        symbol.contentTintColor=color
        actionButton.title=action
        actionButton.bezelColor = .controlAccentColor
        let w=max(104,actionButton.fittingSize.width)
        actionButton.frame=NSRect(x:444-w,y:273,width:w,height:38)
        versionField.isHidden=message.contains(Self.version)
        status.stringValue=message
        let width=actionButton.frame.minX-80
        let height=min(50,ceil(status.cell!.cellSize(forBounds:NSRect(x:0,y:0,width:width,height:1000)).height)+2)
        status.frame=NSRect(x:71,y:292-height/2,width:width,height:height)
        status.toolTip=message

        if readingHistory {
            updateControls.forEach { $0.isHidden=true }
            versionField.isHidden=false
        }
        heading.stringValue=readingHistory ? Self.labels.history : Self.labels.changes
        let body=readingHistory ? fullLog : installedNotes
        if notes.stringValue != body {
            notes.stringValue=body
            let width=scroll.bounds.width-16
            let height=ceil(notes.cell!.cellSize(forBounds:NSRect(x:0,y:0,width:width,height:100000)).height)+4
            notes.frame=NSRect(x:0,y:0,width:width,height:height)
            scroll.contentView.scroll(to:NSPoint(x:0,y:notes.isFlipped ? 0 : max(0,height-scroll.contentSize.height)))
            scroll.reflectScrolledClipView(scroll.contentView)
        }
    }
    fileprivate func detach() {
        guard Self.current === self else { return }
        Self.current=nil
    }
    override func cancelOperation(_ sender:Any?) { if readingHistory { setHistory(false) } else { dismissAbout() } }
    @objc private func dismissAbout() {
        detach()
        if let parent=sheetParent { parent.endSheet(self) } else { close() }
    }
    fileprivate func setHistory(_ show:Bool) {
        guard show != readingHistory, !fullLog.isEmpty else { return }
        readingHistory=show
        updateControls.forEach { $0.isHidden=show }
        history.title=show ? Self.labels.changes : Self.labels.history
        let length=history.fittingSize.width+8
        let extra:CGFloat=show ? 124 : 0
        history.frame=NSRect(x:460-length,y:168+extra,width:length,height:28)
        heading.frame=NSRect(x:24,y:170+extra,width:history.frame.minX-32,height:22)
        scroll.frame=NSRect(x:24,y:68,width:432,height:98+extra)
        render()
    }
    @objc private func historyTapped() { setHistory(!readingHistory) }
    @objc private func changeAutomatic() {
        updater.automatic=automatic.state == .on
        automatic.state=updater.automatic ? .on : .off
    }
    @objc private func checkTapped() {
        dismissAbout(); updater.check()
    }
}

extension ClockController {
    @objc func showReleaseNotes() {
        showClockAbout()
        ClockAbout.current?.setHistory(true)
    }
    @objc func showClockAbout() {
        if let visible=ClockAbout.current {
            visible.setHistory(false)
            visible.makeKeyAndOrderFront(nil)
            return
        }
        let about=ClockAbout(self)
        ClockAbout.current=about
        if let picker=cityPicker?.panel, picker.isVisible {
            picker.beginSheet(about) { _ in about.detach() }
        } else {
            about.center()
            about.makeKeyAndOrderFront(nil)
        }
    }
}
