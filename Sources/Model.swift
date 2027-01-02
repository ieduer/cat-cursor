import AppKit
import Combine
import ServiceManagement

final class Model: ObservableObject {
    /// Tests set CATCURSOR_DIR and get their own settings, so they never touch the real ones.
    private let d = ProcessInfo.processInfo.environment["CATCURSOR_DIR"] == nil ? UserDefaults.standard : UserDefaults(suiteName: "local.catcursor.test")!
    private let file: URL
    private var needsBackup = false
    @Published private(set) var styleNotice: String?
    @Published var custom: [Style] = [] { didSet { scheduleSave() } }
    @Published var selected: String { didSet { d.set(selected, forKey: "selected"); if oldValue != selected && spiderWeaving { spiderWeaving = false }; changed() } }
    @Published var enabled: Bool { didSet { d.set(enabled, forKey: "enabled"); onToggle?(enabled) } }
    /// Temporary web-building turn by the selected pet, never saved as a new selection.
    @Published var spiderWeaving = false { didSet { if oldValue != spiderWeaving { onMode?() } } }
    @Published var idleToy:IdleToy { didSet { d.set(idleToy.rawValue,forKey:"idleToy") } }
    @Published var studioTheme:StudioTheme { didSet { d.set(studioTheme.rawValue,forKey:"studioTheme");changed() } }
    @Published var language:String { didSet { d.set(language,forKey:"language");AppText.use(language);changed() } }
    @Published var spiderAutoWeave: Bool { didSet { d.set(spiderAutoWeave, forKey:"spiderAutoWeave") } }
    @Published var respectReduceMotion: Bool { didSet { d.set(respectReduceMotion, forKey: "respectReduceMotion"); onMotionSettings?() } }
    @Published var energyAware: Bool { didSet { d.set(energyAware, forKey: "energyAware") } }
    @Published var size: Double { didSet { d.set(size, forKey: "size") } }
    @Published var opacity: Double { didSet { d.set(opacity, forKey: "opacity") } }
    @Published var hidePointer: Bool { didSet { d.set(hidePointer, forKey: "hidePointer") } }
    @Published var showDot: Bool { didSet { d.set(showDot, forKey: "showDot") } }
    @Published var hideTyping: Bool { didSet { d.set(hideTyping, forKey: "hideTyping") } }
    @Published var naps: Bool { didSet { d.set(naps, forKey: "naps") } }
    @Published var sounds: Bool { didSet { d.set(sounds, forKey: "sounds") } }
    @Published var soundVolume: Double { didSet { d.set(soundVolume, forKey: "soundVolume") } }
    @Published var loginError: String?
    var onToggle: ((Bool) -> Void)?, onStyle: (() -> Void)?
    var onMode: (() -> Void)?, onMotionSettings: (() -> Void)?, onClearWeb: (() -> Void)?, onPlaceSpider: (() -> Void)?, onWeave: (() -> Void)?
    private var saving: DispatchWorkItem?

    init(file: URL = Store.folder.appendingPathComponent("styles.json")) {
        self.file = file
        d.register(defaults: ["selected": "midnight", "enabled": true, "size": 72, "opacity": 1, "hidePointer": true, "showDot": true, "hideTyping": true, "naps": true, "sounds": true, "soundVolume": 0.5, "spiderAutoWeave": true, "idleToy":"off", "studioTheme":"golden", "language":"system", "respectReduceMotion": true, "energyAware": true])
        // Migrate the removed standalone corner mode to the complete spider pet.
        let oldCorner = d.bool(forKey:"spiderMode")
        let initialSelection = oldCorner ? "orbweaver" : (d.string(forKey:"selected") ?? "midnight")
        selected = initialSelection
        if oldCorner { d.set(initialSelection,forKey:"selected") }
        d.removeObject(forKey:"spiderMode")
        enabled = d.bool(forKey:"enabled")
        idleToy=IdleToy(rawValue:d.string(forKey:"idleToy") ?? "") ?? .off
        studioTheme=StudioTheme(rawValue:d.string(forKey:"studioTheme") ?? "") ?? .golden
        let lang=d.string(forKey:"language") ?? "system";language=lang;AppText.use(lang)
        spiderAutoWeave = d.bool(forKey:"spiderAutoWeave"); respectReduceMotion = d.bool(forKey: "respectReduceMotion"); energyAware = d.bool(forKey: "energyAware")
        size = min(150, max(36, d.double(forKey: "size"))); opacity = min(1, max(0.3, d.double(forKey: "opacity")))
        hidePointer = d.bool(forKey: "hidePointer"); showDot = d.bool(forKey: "showDot"); hideTyping = d.bool(forKey: "hideTyping"); naps = d.bool(forKey: "naps")
        sounds = d.bool(forKey: "sounds"); soundVolume = d.double(forKey: "soundVolume")
        do {
            let saved = try JSONDecoder().decode([Style].self, from: Data(contentsOf: file))
            _custom = Published(initialValue: saved)
        } catch CocoaError.fileReadNoSuchFile {
            // A first launch needs no file until a style is edited.
        } catch {
            needsBackup = true
            styleNotice = "Couldn’t load styles.json. Your original will be backed up before saving edits."
        }
    }
    var all: [Style] { Style.builtins + custom }
    /// Midnight and Spider always lead; do not reorder the stored built-ins.
    var featuredStyles:[Style] {
        let pool=custom.reversed()+Style.builtins
        return ["midnight","orbweaver"].compactMap { id in pool.first(where:{$0.id==id}) } + pool.filter { $0.id != "midnight" && $0.id != "orbweaver" }
    }
    func selectSpider() { if spiderWeaving { spiderWeaving=false }; selected="orbweaver" }
    var current: Style { custom.first { $0.id == selected } ?? Style.builtins.first { $0.id == selected } ?? Style.builtins[0] }

    /// Changing a built-in style makes a copy first, so the originals always stay.
    func edit(_ change: (inout Style) -> Void) {
        var s = current; let old = s; change(&s)
        guard s != old else { return }
        if s.isBuiltin { s.id = UUID().uuidString; if s.name == old.name { s.name = "My \(old.name)" }; custom.append(s); selected = s.id }
        else if let i = custom.firstIndex(where: { $0.id == s.id }) { custom[i] = s; changed() }
    }
    func add(_ s: Style) { custom.append(s); selected = s.id }
    func duplicate() { var s = current; s.id = UUID().uuidString; s.name = "My \(s.name.replacingOccurrences(of: "My ", with: ""))"; add(s) }
    func remove(_ s: Style) { custom.removeAll { $0.id == s.id }; if selected == s.id { selected = "midnight" } }

    func choosePicture() {
        let p = NSOpenPanel(); p.allowedContentTypes = [.png, .jpeg, .gif, .webP, .heic, .tiff]; p.message = "Pick a picture. A PNG with a transparent background looks best."
        guard p.runModal() == .OK, let u = p.url else { return }
        let name = UUID().uuidString + "." + u.pathExtension
        do { try FileManager.default.copyItem(at: u, to: Store.folder.appendingPathComponent(name)); edit { $0.animal = .picture; $0.house = nil; $0.imageFile = name } }
        catch { NSAlert(error: error).runModal() }
    }

    func importTranslation() {
        let p=NSOpenPanel();p.allowedContentTypes=[.json];p.message=L("Choose a local translation JSON file.")
        guard p.runModal() == .OK,let url=p.url else{return}
        do { let id=try AppText.importPack(url);objectWillChange.send();language=id }
        catch { NSAlert(error:error).runModal() }
    }
    func removeTranslation() {
        guard language.hasPrefix("local-") else { return }
        let a=NSAlert();a.messageText=L("Remove imported language…");a.addButton(withTitle:L("Delete"));a.addButton(withTitle:"Cancel")
        guard a.runModal() == .alertFirstButtonReturn else {return}
        do {try AppText.removePack(language);language="system"} catch {NSAlert(error:error).runModal()}
    }
    func exportTranslation() {
        let p=NSSavePanel();p.allowedContentTypes=[.json];p.nameFieldStringValue="cat-cursor-language.json"
        guard p.runModal() == .OK,let url=p.url else{return}
        do { try AppText.template().write(to:url,options:.atomic) } catch { NSAlert(error:error).runModal() }
    }
    var atLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send(); loginError = nil
            do { if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { loginError = error.localizedDescription }
        }
    }
    func sound(_ a: Act) { if sounds { Sounds.shared.play(a, current.animal, volume: soundVolume) } }
    private func changed() { onStyle?() }
    private func scheduleSave() {
        saving?.cancel(); let w = DispatchWorkItem { [weak self] in self?.save() }; saving = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: w)
    }
    func save() {
        // Close, quit and a rejected duplicate launch also call save().
        guard let pending = saving else { return }
        pending.cancel()
        do {
            let data = try JSONEncoder().encode(custom)
            if needsBackup {
                let backup = file.deletingLastPathComponent().appendingPathComponent("styles-unreadable-\(UUID().uuidString).json")
                try FileManager.default.copyItem(at: file, to: backup)
                needsBackup = false
            }
            try data.write(to: file, options: .atomic)
            saving = nil
            styleNotice = nil
        } catch {
            styleNotice = "Styles not saved. \(error.localizedDescription)"
        }
    }
}
