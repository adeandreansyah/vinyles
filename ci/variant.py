p='Vinyyl/AlbumScreen.swift'; s=open(p).read()
s=s.replace("if SystemLook.hasRoundTopButtons {\n            content\n","if SystemLook.hasRoundTopButtons || TestV.v == \"B\" {\n            content\n                .background { if TestV.v == \"B\" { BarFix() } }\n",1)
s=s.replace(".background { OlderNavigationHelp(canSwipeBack: canSwipeBack) }",".background { if TestV.v != \"C\" { OlderNavigationHelp(canSwipeBack: canSwipeBack) } }")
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
