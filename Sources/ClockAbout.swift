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

    private static var updateText: (automatic:String, checking:String, cancel:String, retry:String, download:String, downloading:String, ready:String, available:String) {
        switch W.ui {
        case "zh-Hans": return ("自动检查更新","正在检查更新…","取消","重试","下载更新","正在下载…","下载完成","发现新版本")
        case "zh-Hant": return ("自動檢查更新","正在檢查更新…","取消","重試","下載更新","正在下載…","下載完成","發現新版本")
        case "pt-BR": return ("Buscar atualizações automaticamente","Buscando…","Cancelar","Tentar de novo","Baixar","Baixando…","Download concluído","Nova versão")
        case "ja": return ("アップデートを自動確認","確認中…","キャンセル","再試行","ダウンロード","ダウンロード中…","ダウンロード完了","新しいバージョン")
        case "ko": return ("자동 업데이트 확인","확인 중…","취소","재시도","다운로드","다운로드 중…","다운로드 완료","새 버전")
        case "fr": return ("Vérifier automatiquement les mises à jour","Vérification…","Annuler","Réessayer","Télécharger","Téléchargement…","Téléchargement terminé","Nouvelle version")
        case "de": return ("Automatisch nach Updates suchen","Suche läuft…","Abbrechen","Erneut suchen","Laden","Laden…","Download abgeschlossen","Neue Version")
        case "es": return ("Buscar actualizaciones automáticamente","Buscando…","Cancelar","Reintentar","Descargar","Descargando…","Descarga completa","Nueva versión")
        case "it": return ("Cerca aggiornamenti automaticamente","Verifica…","Annulla","Riprova","Scarica","Download…","Download completato","Nuova versione")
        case "ru": return ("Проверять обновления автоматически","Проверка…","Отмена","Повторить","Скачать","Загрузка…","Загрузка завершена","Новая версия")
        case "ar": return ("تحقق تلقائيًا من التحديثات","جارٍ التحقق…","إلغاء","إعادة المحاولة","تنزيل","جارٍ التنزيل…","اكتمل التنزيل","نسخة جديدة")
        default: return ("Automatically check for updates","Checking…","Cancel","Retry","Download","Downloading…","Download complete","New version")
        }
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
    private let spinner=NSProgressIndicator()
    private let heading=NSTextField(labelWithString:"")
    private let notes=NSTextField(wrappingLabelWithString:"")
    private let scroll=NSScrollView()
    private let installedNotes:String
    private let buildLabel:String
    private var releaseNotes:String?
    private var releaseTitle:String?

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
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isIndeterminate=true
        put(spinner,43,284,16,16)
        status.font = .systemFont(ofSize:13,weight:.medium)
        put(status,71,282,252,20)
        actionButton.target=self
        actionButton.action = #selector(checkTapped)
        actionButton.bezelStyle = .rounded
        actionButton.controlSize = .large
        put(actionButton,330,273,112,38)
        let label=NSTextField(labelWithString:Self.updateText.automatic)
        put(label,40,228,350,20)
        automatic.target=self
        automatic.action = #selector(changeAutomatic)
        automatic.setAccessibilityLabel(label.stringValue)
        automatic.sizeToFit()
        put(automatic,440-automatic.frame.width,238-automatic.frame.height/2,automatic.frame.width,automatic.frame.height)

        heading.font = .systemFont(ofSize:14,weight:.semibold)
        put(heading,24,170,280,22)
        updateControls=[group,divider,symbol,spinner,status,actionButton,label,automatic]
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
        updater.onChange={ [weak self] state in self?.render(state) }
        render(updater.state)
    }

    private func render(_ state:UpdateState) {
        let t=Self.updateText
        automatic.state=updater.automatic ? .on : .off
        let names=["zh-Hans":"软件更新","zh-Hant":"軟體更新","pt-BR":"Atualização","ja":"ソフトウェア更新","ko":"소프트웨어 업데이트","fr":"Mise à jour","de":"Softwareupdate","es":"Actualización","it":"Aggiornamento","ru":"Обновление","ar":"تحديث البرنامج"]
        var message=names[W.ui] ?? "Software update", action=Self.labels.check
        var image="arrow.triangle.2.circlepath.circle.fill", color=NSColor.systemBlue
        var busy=false
        switch state {
        case .idle: break
        case .checking: busy=true; message=t.checking
        case .downloading: busy=true; message=t.downloading
        case .current(let value):
            message=value; image="checkmark.circle.fill"; color = .systemGreen
        case .available(let version,let detail):
            message=t.available+" "+version
            image="arrow.down.circle.fill"; action=t.download
            releaseTitle=version; releaseNotes=detail
        case .ready:
            message=t.ready; image="checkmark.circle.fill"; color = .systemGreen
        case .failed(let value):
            message=value; image="exclamationmark.triangle.fill"; color = .systemOrange; action=t.retry
        }
        if busy { action=t.cancel; spinner.startAnimation(nil) } else { spinner.stopAnimation(nil) }
        spinner.isHidden = !busy
        spinner.setAccessibilityLabel(message)
        symbol.isHidden=busy
        symbol.image=NSImage(systemSymbolName:image,accessibilityDescription:nil)?
            .withSymbolConfiguration(.init(pointSize:17,weight:.medium))
        symbol.contentTintColor=color
        actionButton.title=action
        actionButton.bezelColor=busy ? nil : .controlAccentColor
        let w=max(104,actionButton.fittingSize.width)
        actionButton.frame=NSRect(x:444-w,y:273,width:w,height:38)
        versionField.isHidden=message.contains(Self.version)
        status.stringValue=message
        let width=actionButton.frame.minX-80
        let height=min(50,ceil(status.cell!.cellSize(forBounds:NSRect(x:0,y:0,width:width,height:1000)).height)+2)
        status.frame=NSRect(x:71,y:292-height/2,width:width,height:height)
        status.toolTip=message

        switch state {
        case .available: break
        case .downloading, .ready:
            if let info=updater.downloadNotes {
                releaseTitle=info.version
                releaseNotes=info.detail
            }
        default: releaseTitle=nil; releaseNotes=nil
        }
        if readingHistory {
            spinner.stopAnimation(nil)
            updateControls.forEach { $0.isHidden=true }
            versionField.isHidden=false
        }
        heading.stringValue=readingHistory ? Self.labels.history : Self.labels.changes + (releaseTitle.map { " · "+$0 } ?? "")
        let body=readingHistory ? fullLog : (releaseNotes ?? installedNotes)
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
        updater.onChange=nil
        Self.current=nil
        if case .checking=updater.state { updater.cancel() }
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
        render(updater.state)
    }
    @objc private func historyTapped() { setHistory(!readingHistory) }
    @objc private func changeAutomatic() {
        updater.automatic=automatic.state == .on
        automatic.state=updater.automatic ? .on : .off
    }
    @objc private func checkTapped() {
        switch updater.state {
        case .checking, .downloading: updater.cancel()
        case .available: updater.download()
        default: updater.check()
        }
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
