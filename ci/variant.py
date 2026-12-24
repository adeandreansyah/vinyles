p='Vinyyl/AlbumScreen.swift'; s=open(p).read()
a="""        .toolbarBackground(colors.top, for: .navigationBar)
        .toolbarBackgroundVisibility(.visible, for: .navigationBar)
"""
assert a in s
s=s.replace(a,"        .modifier(LineVariant(top: colors.top))\n")
s+="""
struct LineVariant: ViewModifier {
  let top: Color
  static let v = ProcessInfo.processInfo.environment["VARIANT"] ?? "A"
  static func setUp() { guard v == "D" else { return }
    let a = UINavigationBarAppearance(); a.configureWithOpaqueBackground(); a.shadowColor = .clear
    UINavigationBar.appearance().standardAppearance = a; UINavigationBar.appearance().scrollEdgeAppearance = a; UINavigationBar.appearance().compactAppearance = a }
  @ViewBuilder func body(content: Content) -> some View {
    switch Self.v {
    case "C", "E": content.toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 0).background(top) }
        .background { if Self.v == "E" { BarFix() } }
    case "B": content.toolbarBackground(top, for: .navigationBar).toolbarBackgroundVisibility(.visible, for: .navigationBar).background { BarFix() }
    default: content.toolbarBackground(top, for: .navigationBar).toolbarBackgroundVisibility(.visible, for: .navigationBar)
    }
  }
}
struct BarFix: UIViewControllerRepresentable {
  final class C: UIViewController {
    override func viewWillAppear(_ a: Bool) { super.viewWillAppear(a); fix() }
    override func viewDidAppear(_ a: Bool) { super.viewDidAppear(a); fix() }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); fix() }
    func fix() {
      guard let bar = navigationController?.navigationBar else { return }
      if LineVariant.v == "E" { bar.barStyle = .black; navigationController?.setNeedsStatusBarAppearanceUpdate(); return }
      func clear(_ a: UINavigationBarAppearance?) -> UINavigationBarAppearance? { a.map { let b = $0.copy(); b.shadowColor = .clear; return b } }
      bar.standardAppearance = clear(bar.standardAppearance)!; bar.scrollEdgeAppearance = clear(bar.scrollEdgeAppearance)
      if let i = bar.topItem { i.standardAppearance = clear(i.standardAppearance); i.scrollEdgeAppearance = clear(i.scrollEdgeAppearance) }
    }
  }
  func makeUIViewController(context: Context) -> C { C() }
  func updateUIViewController(_ c: C, context: Context) { DispatchQueue.main.async { c.fix() } }
}
"""
open(p,'w').write(s)
p='Vinyyl/VinyylApp.swift'; s=open(p).read(); s=s.replace("struct VinyylApp: App {","struct VinyylApp: App {\n    init() { LineVariant.setUp() }"); open(p,'w').write(s)
