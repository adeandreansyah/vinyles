p='Vinyyl/AlbumScreen.swift'; s=open(p).read()
s=s.replace("if SystemLook.hasRoundTopButtons {\n            content\n","if SystemLook.hasRoundTopButtons || TestV.v == \"B\" {\n            content\n                .background { if TestV.v == \"B\" { BarFix() } }\n",1)
s=s.replace(".background { OlderNavigationHelp(canSwipeBack: canSwipeBack, isWhitePage: colors.isWhite) }",".background { if TestV.v != \"C\" { OlderNavigationHelp(canSwipeBack: canSwipeBack, isWhitePage: colors.isWhite) } }")
s+="""
enum TestV { static let v = ProcessInfo.processInfo.environment["VARIANT"] ?? "A" }
struct BarFix: UIViewControllerRepresentable {
  final class C: UIViewController {
    override func viewWillAppear(_ a: Bool) { super.viewWillAppear(a); fix() }
    override func viewDidAppear(_ a: Bool) { super.viewDidAppear(a); fix() }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); fix() }
    func fix() {
      guard let bar = navigationController?.navigationBar else { return }
      func clear(_ a: UINavigationBarAppearance?) -> UINavigationBarAppearance? { a.map { let b = $0.copy(); b.shadowColor = .clear; return b } }
      bar.standardAppearance = clear(bar.standardAppearance)!; bar.scrollEdgeAppearance = clear(bar.scrollEdgeAppearance)
      if let i = bar.topItem { i.standardAppearance = clear(i.standardAppearance); i.scrollEdgeAppearance = clear(i.scrollEdgeAppearance) }
    }
  }
  func makeUIViewController(context: Context) -> C { C() }
  func updateUIViewController(_ c: C, context: Context) { DispatchQueue.main.async { c.fix() } }
}
"""
open(p,'w').write(s); assert 'BarFix() }' in s and '!= "C"' in s

p='Vinyyl/TearSound.swift'; s=open(p).read()
a="Self.load(\"tear-\\($0)\")"; assert a in s
s=s.replace(a,"Self.load(\"tear-\\($0)\")!").replace('ending = Self.load("tear-off")','ending = Self.load("tear-off")!'); open(p,'w').write(s)

p='Vinyyl/MusicLibrary.swift'; s=open(p).read()
a="        self.usesSamples = usesSamples\n        guard usesSamples else"; assert a in s
s=s.replace(a,"        let usesSamples = usesSamples && ProcessInfo.processInfo.environment[\"REAL\"] == nil\n"+a); open(p,'w').write(s)

s=open(p).read(); a="        albums = SampleData.albums\n"; assert a in s
s=s.replace(a,"""        albums = SampleData.albums
        if ProcessInfo.processInfo.environment["ONLINE"] != nil {
            let real = [("SOUR", "Olivia Rodrigo"), ("The Life of Pablo", "Kanye West"), ("The Forever Story", "JID"), ("Whole Lotta Red", "Playboi Carti"), ("The Beatles (The White Album)", "The Beatles")]
            albums = real.enumerated().map { var a = Album(id: 900 + $0, title: $1.0, artist: $1.1, songs: SampleData.albums[1].songs, colors: [.gray, .gray]); a.libraryID = UInt64(900 + $0)
                a.storeID = [nil, "i.odd", "-555", ProcessInfo.processInfo.environment["ONLINE"], nil][$0]; return a }
            let list = albums; Task { await OnlineCovers.shared.use(list) }
        }
"""); open(p,'w').write(s)

p='Vinyyl/AlbumScreen.swift'; s=open(p).read()
for a,b in [('sleeveDiscSize(width * openedShare)','sleeveDiscSize(TestV.v == "OLD" ? side : width * openedShare)'),
            ('            RecordDisc(album: album)\n','            RecordDisc(album: album, isSpinning: TestV.v == "OLD" ? false : nil)\n')]:
    assert s.count(a)==1,a; s=s.replace(a,b)
open(p,'w').write(s)
p='Vinyyl/Turntable.swift'; s=open(p).read(); a='        let flat = face().drawingGroup()\n'; assert a in s
s=s.replace(a,'        let flat = Group { if TestV.v == "OLD" { face() } else { face().drawingGroup() } }\n'); open(p,'w').write(s)

p='Vinyyl/AlbumBrowser.swift'; s=open(p).read()
for a,b in [('.smooth(duration: 0.7)','.smooth(duration: TestV.v == "SLOW" ? 7 : 0.7)'),('Task.sleep(for: .seconds(seconds))','Task.sleep(for: .seconds(TestV.v == "SLOW" ? seconds * 8 : seconds))')]:
    assert s.count(a)==1,a; s=s.replace(a,b)
open(p,'w').write(s)

p='Vinyyl/AlbumScreen.swift'; s=open(p).read()
def r(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a); s=s.replace(a,b)
r("        .environment(\\.colorScheme, colors.scheme)\n        .sensory","        .modifier(DbgScheme(scheme: colors.scheme))\n        .sensory")
r("            setClockColor() // Once more","            dbg(\"did\"); if TestV.v == \"G\" { navigationController?.overrideUserInterfaceStyle = .dark }; if TestV.v == \"H\" { view.window?.overrideUserInterfaceStyle = .dark }; if TestV.v == \"I\", let n = navigationController { var c: AnyClass? = type(of: n); dbgLog += \" class\"; while let k = c { dbgLog += \"/\\(String(describing: k).prefix(40))\"; c = k.superclass(); if k == UINavigationController.self { break } }; if let w = view.window?.rootViewController { dbgLog += \" root\\(String(describing: type(of: w)).prefix(40)) rpref\\(w.preferredStatusBarStyle.rawValue) rchild\\(w.childForStatusBarStyle.map { String(describing: type(of: $0)).prefix(40) } ?? \"-\")\" } }\n            for t in [0.3, 0.8, 1.6] { DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in self?.dbg(\"\\(t)\"); if TestV.v == \"F\" { self?.setClockColor(); self?.navigationController?.setNeedsStatusBarAppearanceUpdate() } } }\n            setClockColor() // Once more")
r("        private func setClockColor() {","""        var dbgLog = ""
        func dbg(_ w: String) {
            guard let n = navigationController else { dbgLog += " \\(w):nonav"; return }
            dbgLog += " \\(w):bar\\(n.navigationBar.barStyle.rawValue) pref\\(n.preferredStatusBarStyle.rawValue) child\\(n.childForStatusBarStyle.map { "\\(type(of: $0))".prefix(30) } ?? "-") real\\(view.window?.windowScene?.statusBarManager?.statusBarStyle.rawValue ?? -1) hid\\(n.isNavigationBarHidden) show\\(isShowing)"
            n.navigationBar.accessibilityIdentifier = dbgLog
        }
        private func setClockColor() {""")
s+="""
struct DbgScheme: ViewModifier { let scheme: ColorScheme
  func body(content: Content) -> some View { if TestV.v == "D" { content } else { content.environment(\\.colorScheme, scheme) } } }
"""
open(p,'w').write(s)

p='Vinyyl/AlbumScreen.swift'; s=open(p).read(); a="            let look: UIUserInterfaceStyle = isWhitePage ? .light : .unspecified"; assert a in s
s=s.replace(a,"            guard TestV.v != \"G\" else { return }\n"+a); open(p,'w').write(s)
p='Vinyyl/AlbumColors.swift'; s=open(p).read(); a="static let top = 0.17"; assert a in s
s=s.replace(a,'static let top = TestV.v == "J" ? 0.11 : 0.17'); open(p,'w').write(s)
