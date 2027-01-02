import SwiftUI
import UniformTypeIdentifiers

private let gold = Color(nsColor: NSColor(hex: "E5B437")), page = Color(nsColor: NSColor(hex: "E8E8E8")), card = Color(nsColor: NSColor(hex: "F5F5F3"))

struct Pill: ButtonStyle {
    var on = false
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 12, weight: on ? .semibold : .medium)).lineLimit(1).fixedSize()
            .padding(.horizontal, 12).frame(height: 28)
            .background(Capsule().fill(on ? gold : (c.isPressed ? Color.black.opacity(0.12) : card)))
            .foregroundStyle(.black).contentShape(Capsule())
    }
}

/// Per-window state. Keep this in one observable object so command-line
/// toolchains without the SwiftUI State macro can build the editor too.
final class Stage: ObservableObject {
    let anim = Animator()
    @Published var act = Act.idle
    @Published var bones = false
    @Published var tab = CommandLine.arguments.contains("--cursortab") ? 1 : 0
    @Published var confirmDelete: Style?
    var cue: Act?
    static weak var shown: Stage?          // for filming the window
    init() { Stage.shown = self }
    var gait: Float { act == .run ? 2.7 : 1.5 }
    func play(_ a: Act) { act = a; cue = a; anim.play(a, restart: true) }
}

struct StageView: NSViewRepresentable {
    let stage: Stage, model: Model
    final class Host: NSView {
        let cat = CatView(frame: .zero), sparks = SparkView(frame: .zero), powers = Powers(); var lit = false, link: CADisplayLink?, last: CFTimeInterval = 0, stage: Stage!, model: Model!
        override init(frame: NSRect) { super.init(frame: frame); addSubview(sparks); addSubview(cat) }
        required init?(coder: NSCoder) { fatalError() }
        override func layout() { super.layout(); cat.frame = bounds; sparks.frame = bounds }
        override func viewDidMoveToWindow() {
            link?.invalidate(); link = nil; last = 0
            if window != nil { link = displayLink(target: self, selector: #selector(tick(_:))); link?.add(to: .main, forMode: .common) }
        }
        override func mouseDragged(with e: NSEvent) { stage.anim.heading = wrapAngle(stage.anim.heading + Float(e.deltaX) * 0.014) }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }
        @objc func tick(_ l: CADisplayLink) {
            guard window?.occlusionState.contains(.visible) == true else { last = 0; return }
            let dt = last == 0 ? 1 / 60.0 : min(0.05, l.timestamp - last); last = l.timestamp
            stage.anim.house = model.current.house
            stage.anim.spider = model.current.animal == .spider
            stage.anim.spiderLegSpan = model.current.ears
            stage.anim.gait = stage.gait
            if stage.anim.finished { stage.anim.play(stage.act, restart: true) }
            stage.anim.step(Float(dt))
            // The preview runs on the spot, so its trail is carried backwards instead.
            let s = model.current, a = stage.anim, k = bounds.width / CGFloat(canvasW), h = CGFloat(a.heading), v: CGFloat = a.act == .run ? 420 : 0, feet = CGPoint(x: 120 * k, y: 58 * k)
            cat.render(a, s, bones: stage.bones)
            powers.step(dt, s.animal == .picture ? .none : s.power, style: s, feet: feet, k: k, act: a.act, cue: stage.cue, paw: CGPoint(x: feet.x + cos(h) * 33 * k, y: feet.y + sin(h) * 14 * k), drift: CGVector(dx: -cos(h) * v * k, dy: -sin(h) * v * 0.42 * k)); stage.cue = nil
            if !powers.empty || lit { lit = !powers.empty; sparks.show(powers.sparks(s, k: k), bounds) }
        }
    }
    func makeNSView(context: Context) -> Host { let h = Host(frame: .zero); h.stage = stage; h.model = model; return h }
    func updateNSView(_ v: Host, context: Context) {}
}

/// Left-aligned rows that wrap.
struct Flow: Layout {
    var gap: CGFloat = 6
    private func place(_ w: CGFloat, _ s: Subviews) -> (CGSize, [CGRect]) {
        var rows: [[(Int, CGSize)]] = [[]], x: CGFloat = 0
        for (i, v) in s.enumerated() { let z = v.sizeThatFits(.unspecified); if x + z.width > w, x > 0 { rows.append([]); x = 0 }; rows[rows.count - 1].append((i, z)); x += z.width + gap }
        var out = [CGRect](repeating: .zero, count: s.count), y: CGFloat = 0
        for r in rows {
            let total = r.reduce(0) { $0 + $1.1.width } + gap * CGFloat(max(0, r.count - 1)); var px = (w - total) / 2; let h = r.map(\.1.height).max() ?? 0
            for (i, z) in r { out[i] = CGRect(x: px, y: y, width: z.width, height: z.height); px += z.width + gap }
            y += h + gap
        }
        return (CGSize(width: w, height: max(0, y - gap)), out)
    }
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { place(p.width ?? 480, subviews).0 }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, r) in place(b.width, subviews).1.enumerated() { subviews[i].place(at: CGPoint(x: b.minX + r.minX, y: b.minY + r.minY), proposal: .init(r.size)) }
    }
}

enum Thumbs {
    private static var cache: [String: NSImage] = [:]
    static func image(_ s: Style) -> NSImage {
        let key = "\(s)"; if let i = cache[key] { return i }
        if cache.count > 150 { cache.removeAll() }
        if let image = s.house?.icon { return NSImage(cgImage: image, size: NSSize(width: 72,height: 72)) }
        let crop = s.house != nil ? CGRect(x: 38, y: 30, width: 164, height: 164)
            : (s.animal == .picture ? CGRect(x: 52, y: 40, width: 136, height: 136) : CGRect(x: 52, y: 38, width: 142, height: 142))
        let i = Still.image(s, heading: -2.2, scale: 1.4, crop: crop).map { NSImage(cgImage: $0, size: NSSize(width: 72, height: 72)) } ?? NSImage()
        cache[key] = i; return i
    }
}

struct Studio: View {
    @ObservedObject var model: Model
    @StateObject var stage = Stage()
    private static let webPreview = SpiderWebCompanion.previewImage() ?? NSImage()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Group {
                    if model.spiderMode { Image(nsImage: Self.webPreview).resizable().scaledToFit().frame(width: 32,height: 32) }
                    else { Image(nsImage: Still.head(model.current, px: 64).map { NSImage(cgImage: $0, size: NSSize(width: 32, height: 32)) } ?? NSImage()) }
                }.accessibilityHidden(true)
                Text(model.spiderMode ? "Spider Web · Cat Cursor" : "Cat Cursor").font(.system(size: 17, weight: .bold))
                Spacer()
                Toggle(isOn: $model.enabled) { Text(model.enabled ? "On" : "Off").font(.system(size: 13, weight: .semibold)) }.toggleStyle(.switch).tint(gold)
                    .accessibilityLabel("Cat cursor")
            }.padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 6)

            HStack(alignment: .top, spacing: 18) {
                VStack(spacing: 12) {
                    if model.spiderMode {
                        ZStack(alignment: .topTrailing) {
                            RoundedRectangle(cornerRadius: 17).fill(Color(red: 0.19, green: 0.21, blue: 0.23))
                            Image(nsImage: Self.webPreview).resizable().scaledToFit().padding(10)
                        }.frame(maxWidth: .infinity).frame(height: 326)
                        Text("An independent orb-weaver. Silk stays anchored as its eight legs walk and weave.")
                            .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        HStack { Button("Clear web") { model.onClearWeb?() }.buttonStyle(Pill()); Button("Move to this display") { model.onPlaceSpider?() }.buttonStyle(Pill()) }.disabled(!model.enabled)
                    } else {
                    ZStack(alignment: .bottomTrailing) {
                        ZStack {
                            Ellipse().fill(Color.black.opacity(0.055)).frame(width: 300, height: 126).offset(y: 74)
                            StageView(stage: stage, model: model).frame(width: 436, height: 400).offset(y: -20)
                        }.frame(maxWidth: .infinity).frame(height: 326).clipped()
                        HStack(spacing: 6) {
                            Text("Drag to turn").font(.system(size: 11)).foregroundStyle(.secondary)
                            Button("Show bones") { stage.bones.toggle() }.buttonStyle(Pill(on: stage.bones)).disabled(model.current.animal == .picture)
                        }
                    }
                    Flow {
                        ForEach(Act.allCases) { a in Button(a.label) { stage.play(a); model.sound(a) }.buttonStyle(Pill(on:stage.act == a)) }
                        if model.current.animal == .spider { Button(model.spiderWeaving ? "Return to Cursor":"Weave Web") { model.onWeave?() }.buttonStyle(Pill(on:model.spiderWeaving)).disabled(!model.enabled) }
                    }
                    }
                }.frame(maxWidth: .infinity)

                VStack(spacing: 10) {
                    if let notice = model.styleNotice {
                        Text(notice).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                    }
                    Picker("", selection: $stage.tab) { Text("Style").tag(0); Text("Cursor").tag(1) }.pickerStyle(.segmented).labelsHidden().disabled(model.spiderMode)
                    ScrollView { Group { if stage.tab == 0 && !model.spiderMode { StyleEditor(model: model) } else { CursorSettings(model: model) } }.padding(14) }
                        .background(RoundedRectangle(cornerRadius: 14).fill(card))
                }.frame(width: 300)
            }.padding(.horizontal, 20)

            gallery.padding(.top, 12)
        }
        .frame(minWidth: 860, minHeight: 690).background(page).preferredColorScheme(.light).tint(gold)
        .confirmationDialog("Delete “\(stage.confirmDelete?.name ?? "")”?", isPresented: Binding(get: { stage.confirmDelete != nil }, set: { if !$0 { stage.confirmDelete = nil } })) {
            Button("Delete style", role: .destructive) { if let s = stage.confirmDelete { model.remove(s) }; stage.confirmDelete = nil }
        } message: { Text("You can't get it back.") }
    }

    private var gallery: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("Styles").font(.system(size: 13, weight: .bold))
                Spacer()
                Button("Surprise me") { model.spiderMode = false; model.add(.random()) }.buttonStyle(Pill())
                Button("Copy this style") { model.duplicate() }.buttonStyle(Pill()).disabled(model.spiderMode)
                if !model.spiderMode && !model.current.isBuiltin { Button("Delete") { stage.confirmDelete = model.current }.buttonStyle(Pill()) }
            }.padding(.horizontal, 20)
            ScrollViewReader { sc in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button { model.spiderMode = true } label: {
                            VStack(spacing: 2) {
                                Image(nsImage: Self.webPreview).resizable().scaledToFit().frame(width: 78,height: 72)
                                    .background(RoundedRectangle(cornerRadius: 9).fill(Color(red: 0.19, green: 0.21, blue: 0.23)))
                                Text("Spider Web").font(.system(size: 11, weight: model.spiderMode ? .bold : .regular)).lineLimit(1).frame(width: 78)
                            }.padding(.vertical, 6).padding(.horizontal, 4)
                                .background(RoundedRectangle(cornerRadius: 12).fill(model.spiderMode ? gold.opacity(0.45) : card)).contentShape(Rectangle())
                        }.buttonStyle(.plain).id("spider-web").accessibilityLabel("Spider Web Companion").accessibilityAddTraits(model.spiderMode ? .isSelected : [])
                        ForEach(model.custom.reversed() + Style.builtins) { s in
                            Button { model.spiderMode = false; if model.spiderWeaving { model.spiderWeaving=false }; model.selected = s.id } label: {
                                VStack(spacing: 2) {
                                    Image(nsImage: Thumbs.image(s)).frame(width: 78, height: 72)
                                    Text(s.name).font(.system(size: 11, weight: s.id == model.selected && !model.spiderMode ? .bold : .regular)).lineLimit(1).frame(width: 78)
                                }.padding(.vertical, 6).padding(.horizontal, 4)
                                .background(RoundedRectangle(cornerRadius: 12).fill(s.id == model.selected && !model.spiderMode ? gold.opacity(0.45) : card)).contentShape(Rectangle())
                            }.buttonStyle(.plain).id(s.id).accessibilityLabel(s.name).accessibilityAddTraits(s.id == model.selected && !model.spiderMode ? .isSelected : [])
                        }
                    }.padding(.horizontal, 20).padding(.bottom, 16)
                }.onAppear { let first = model.spiderMode ? "spider-web" : (CommandLine.arguments.contains("--film") ? "voltpaw" : model.selected); DispatchQueue.main.async { sc.scrollTo(first, anchor: .center) } }
                .onChange(of: model.selected) { _, n in withAnimation { sc.scrollTo(n, anchor: .center) } }
            }
        }
    }
}

struct StyleEditor: View {
    @ObservedObject var model: Model
    private func bind<T>(_ k: WritableKeyPath<Style, T>) -> Binding<T> { Binding(get: { model.current[keyPath: k] }, set: { v in model.edit { $0[keyPath: k] = v } }) }
    private func color(_ t: String, _ k: WritableKeyPath<Style, String>) -> some View {
        HStack { Text(t); Spacer(); ColorPicker(t, selection: Binding(get: { Color(nsColor: NSColor(hex: model.current[keyPath: k])) }, set: { c in let h = NSColor(c).hex; model.edit { $0[keyPath: k] = h } }), supportsOpacity: false).labelsHidden() }
    }
    private func slider(_ t: String, _ k: WritableKeyPath<Style, Float>, _ r: ClosedRange<Float>) -> some View {
        HStack { Text(t).frame(width: 84, alignment: .leading); Slider(value: bind(k), in: r).accessibilityLabel(t) }
    }
    private func title(_ t: String) -> some View { Text(t).font(.system(size: 12, weight: .bold)).padding(.top, 8) }

    var body: some View {
        let s = model.current, pic = s.animal == .picture
        VStack(alignment: .leading, spacing: 9) {
            HStack { Text("Name"); TextField("Name", text: bind(\.name)).textFieldStyle(.roundedBorder) }
            if s.isBuiltin { Text("Change anything to start your own copy.").font(.system(size: 11)).foregroundStyle(.secondary) }
            if s.house == nil {
                Picker("Character", selection: Binding(get: { s.animal }, set: { a in model.edit { let old = $0.animal; if $0.word == old.word { $0.word = a.word }; $0.animal = a; $0.house = nil; if a == .fox { $0.fluff = 2.4 } else if old == .fox { $0.fluff = 1 } } })) { ForEach(Animal.allCases) { Text($0.label).tag($0) } }
            }
            if let house = s.house {
                Text("九院爭鋒 · " + (House.styles.first { $0.house == house }?.name ?? s.name))
                color("Main colour", \.fur)
                color("Details", \.accessoryColor)
                color("Second colour", \.fur2)
                color("Highlights", \.eye)
                Picker("Power", selection: bind(\.power)) { ForEach(Power.allCases) { Text($0.label).tag($0) } }
                Button("Use my own picture…") { model.choosePicture() }
            } else if pic {
                HStack { Text("Emoji"); TextField("🐸", text: Binding(get: { s.emoji }, set: { v in model.edit { $0.emoji = v.last.map(String.init) ?? ""; $0.imageFile = nil } })).textFieldStyle(.roundedBorder).frame(width: 60); Spacer(); Button("Emoji list") { NSApp.orderFrontCharacterPalette(nil) } }
                Button("Use my own picture…") { model.choosePicture() }
            } else if s.animal == .spider {
                title("Arachnid")
                Picker("Pattern", selection: bind(\.pattern)) { Text("Solid").tag(Pattern.solid); Text("Dorsal markings").tag(Pattern.tabby) }
                color("Body colour", \.fur); color("Legs and markings", \.fur2)
                color("Eyes", \.eye); color("Pupils", \.pupil)
                slider("Eye size", \.eyeSize, 0.6...1.4); slider("Pupil size", \.pupilSize, 0.3...0.95)
                slider("Abdomen", \.chub, 0.8...1.35); slider("Thorax", \.head, 0.8...1.25)
                slider("Leg span", \.ears, 0.6...1.4)
                Toggle("Weave after 50 seconds idle", isOn: $model.spiderAutoWeave)
                Button(model.spiderWeaving ? "Return to cursor" : "Weave a web now") { model.onWeave?() }.disabled(!model.enabled || model.spiderMode)
            } else {
                title("Coat")
                Picker("Pattern", selection: bind(\.pattern)) { ForEach(Pattern.allCases) { Text($0.label).tag($0) } }
                color("Main colour", \.fur)
                if s.pattern != .solid || s.animal == .bear { color("Second colour", \.fur2) }
                color("Inside of ears", \.inner)
                title("Face")
                color("Eyes", \.eye); color("Pupils", \.pupil)
                slider("Eye size", \.eyeSize, 0.6...1.4); slider("Pupil size", \.pupilSize, 0.3...0.95)
                if s.animal == .cat || s.animal == .bunny || s.animal == .bear { Toggle("Nose", isOn: bind(\.nose)) }
                title("Shape")
                slider("Body", \.chub, 0.8...1.35); slider("Head", \.head, 0.8...1.25); slider("Ears", \.ears, 0.5...1.5); slider("Tail", \.tail, 0.4...1.3)
                if s.animal != .bunny && s.animal != .bear { slider("Tail fluff", \.fluff, 0.8...3) }
                title("Extras")
                Picker("Wearing", selection: bind(\.accessory)) { ForEach(Accessory.allCases) { Text($0.label).tag($0) } }
                if s.accessory != .none || s.pattern.rawValue >= 6 { color("Its colour", \.accessoryColor) }
                Picker("Power", selection: bind(\.power)) { ForEach(Power.allCases) { Text($0.label).tag($0) } }
            }
            title("Sticker")
            color("Edge colour", \.outline); slider("Edge width", \.outlineWidth, 0...2)
            HStack { Text("Says"); TextField("MEOW!", text: Binding(get: { s.word }, set: { v in model.edit { $0.word = String(v.prefix(10)) } })).textFieldStyle(.roundedBorder) }
            color(s.power == .none ? "Hearts and stars" : "Power colour", \.accent)
        }.font(.system(size: 12.5)).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CursorSettings: View {
    @ObservedObject var model: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Spider Web Companion", isOn: $model.spiderMode)
            if model.current.animal == .spider && !model.spiderMode {
                Toggle("Weave after 50 seconds idle", isOn:$model.spiderAutoWeave)
                Button(model.spiderWeaving ? "Return to cursor" : "Weave a web now") { model.onWeave?() }.disabled(!model.enabled)
                if model.spiderWeaving { Text("Move or click to resume following.").font(.caption).foregroundStyle(.secondary) }
            }
            if model.spiderMode || model.spiderWeaving {
                Text("The spider weaves in the screen corner. Your normal pointer stays visible; all clicks pass through.").font(.caption).foregroundStyle(.secondary)
                HStack { Button("Clear web") { model.onClearWeb?() }; Button("Move to this display") { model.onPlaceSpider?() } }.disabled(!model.enabled)
            }
            Toggle("Respect system Reduce Motion", isOn: $model.respectReduceMotion)
            Toggle("Adapt animation to Low Power Mode", isOn: $model.energyAware)
            Divider()
            HStack { Text("Size").frame(width: 60, alignment: .leading); Slider(value: $model.size, in: 36...150).accessibilityLabel("Size") }
            HStack { Text("Opacity").frame(width: 60, alignment: .leading); Slider(value: $model.opacity, in: 0.3...1).accessibilityLabel("Opacity") }
            Divider()
            Toggle("Hide the normal arrow", isOn: $model.hidePointer).disabled(model.spiderMode)
            Toggle("Show a dot where you click", isOn: $model.showDot).disabled(!model.hidePointer || model.spiderMode)
            Toggle("Step aside while I type", isOn: $model.hideTyping)
            Toggle("Nap when I'm away", isOn: $model.naps)
            Divider()
            Toggle("Sound effects", isOn: Binding(get: { model.sounds }, set: { model.sounds = $0; model.sound(.meow) }))
            HStack { Text("Volume").frame(width: 60, alignment: .leading); Slider(value: $model.soundVolume, in: 0.05...1) { if !$0 { model.sound(.meow) } }.accessibilityLabel("Sound effects volume") }.disabled(!model.sounds)
            Divider()
            Toggle("Open when I log in", isOn: Binding(get: { model.atLogin }, set: { model.atLogin = $0 }))
            if let e = model.loginError { Text(e).font(.system(size: 11)).foregroundStyle(.red) }
            Divider()
            Text("What it reacts to").font(.system(size: 12, weight: .bold))
            Text("Click: taps with a paw\nDrag: pulls with both paws\nScroll: rolls up\nVolume keys: talks\nGentle shake: purrs\nHard shake: gets dizzy\nAn app opening: waits with you\nLeft alone: sits, then sleeps").font(.system(size: 12)).lineSpacing(4).foregroundStyle(.secondary)
            Text("Control-Option-Command-C turns the cat on or off from anywhere.").font(.system(size: 12)).foregroundStyle(.secondary)
        }.font(.system(size: 12.5)).toggleStyle(.checkbox).frame(maxWidth: .infinity, alignment: .leading)
    }
}
