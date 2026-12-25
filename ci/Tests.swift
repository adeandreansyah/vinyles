import XCTest
final class ShelfTests: XCTestCase {
  let app = XCUIApplication()
  override func setUp() { continueAfterFailure = true; app.launch(); sleep(3)
    let b = app.buttons["Show albums as a shelf"].firstMatch; if b.exists { b.tap(); sleep(1); app.terminate(); app.launch(); sleep(3) } }
  var shelf: XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Albums'")).firstMatch }
  var area: CGRect { let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show albums'")).firstMatch.frame; return CGRect(x: 0, y: b.maxY + 24, width: app.frame.width, height: app.frame.width) }
  var value: String { shelf.value as? String ?? "nil" }
  func tap(_ f: CGFloat, _ y: CGFloat = 0.36) { let r = area; app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: r.minX + r.width*f, dy: r.minY + r.width*y)).tap(); sleep(2) }
  func pixel(_ img: CGImage, _ fx: CGFloat, _ fy: CGFloat) -> [Int] {
    let r = area, k = CGFloat(img.width)/app.frame.width
    let x = Int((r.minX + r.width*fx)*k), y = Int((r.minY + r.width*fy)*k)
    var d = [UInt8](repeating: 0, count: 4)
    let c = CGContext(data: &d, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.draw(img, in: CGRect(x: -x, y: y - img.height + 1, width: img.width, height: img.height))
    return d.prefix(3).map(Int.init) }
  func testLook() {
    let f = shelf.frame; XCTAssertTrue(f.minX > -2 && f.maxX < app.frame.width + 2 && abs(f.minY - area.minY) < 6, "frame \(f) area \(area)")
    let img = XCUIScreen.main.screenshot().image.cgImage!
    let white = { (p: [Int]) in p.allSatisfy { $0 > 225 } }
    func check(_ n: String, _ x: CGFloat, _ y: CGFloat, _ w: Bool) { let p = pixel(img, x/393, y/393); XCTAssertEqual(white(p), w, "\(n) \(p) frame \(shelf.frame)") }
    check("centre spine", 196, 250, false); check("gap left", 178, 140, true); check("gap right", 215, 140, true)
    check("left cover", 100, 140, false); check("right cover", 293, 140, false)
    check("above slope left", 115, 15, true); check("above slope right", 278, 15, true)
    check("below slope left", 115, 268, true); check("far left cover", 25, 140, false); check("far right cover", 370, 140, false)
    let names = app.staticTexts.allElementsBoundByIndex.count; tap(0.5); print("AFTER SWIPE START \(value) \(names)"); XCTAssertTrue(value.hasPrefix("Cry Baby"), "starts on the 4th record: \(value)")
  }
  func testFlow() {
    XCTAssertEqual(value, "No record pulled out")
    XCTAssertTrue(app.staticTexts["the cure, Olivia Rodrigo"].exists || app.staticTexts["the cure"].exists)
    tap(0.75); XCTAssertEqual(value, "Album 6, Artist Name")
    do { let img = XCUIScreen.main.screenshot().image.cgImage!
      for (x, y, w) in [(0.147, 0.36, true), (0.853, 0.36, true), (0.109, 0.36, false), (0.891, 0.36, false), (0.079, 0.45, false), (0.921, 0.45, false), (0.034, 0.36, false), (0.966, 0.36, false), (0.079, 0.08, true), (0.921, 0.08, true), (0.240, 0.36, false), (0.760, 0.36, false)] as [(CGFloat, CGFloat, Bool)] {
        let q = pixel(img, x, y); XCTAssertEqual(q.allSatisfy { $0 > 225 }, w, "open \(x) \(y) \(q)") } }
    let p = pixel(XCUIScreen.main.screenshot().image.cgImage!, 0.35, 0.2); XCTAssertTrue(p[1] > p[0], "open cover should be teal \(p)")
    let home = area
    app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: home.midX, dy: home.minY + home.width * 0.36)).tap(); sleep(2)
    XCTAssertTrue(button("Peel").exists, "second tap opens the page"); back()
    XCTAssertEqual(value, "Album 6, Artist Name", "still pulled out")
    let r = area, o = app.coordinate(withNormalizedOffset: .zero)
    let a = o.withOffset(CGVector(dx: r.midX+80, dy: r.minY+140)), b = o.withOffset(CGVector(dx: r.midX-57, dy: r.minY+140))
    a.press(forDuration: 0.05, thenDragTo: b, withVelocity: 200, thenHoldForDuration: 0.5); sleep(2)
    XCTAssertEqual(value, "No record pulled out", "swipe closes")
    do { let img = XCUIScreen.main.screenshot().image.cgImage!
      XCTAssertTrue(pixel(img, 0.5, 0.65).contains { $0 < 225 }, "settled: spine in the middle")
      XCTAssertTrue(pixel(img, 0.45, 0.36).allSatisfy { $0 > 225 } && pixel(img, 0.55, 0.36).allSatisfy { $0 > 225 }, "settled: gaps beside it") }
    tap(0.5); XCTAssertNotEqual(value, "Cry Baby, Vince Staples", "swipe moved"); XCTAssertNotEqual(value, "No record pulled out")
    print("AFTER SWIPE", value)
    app.buttons["Show albums as a grid"].tap(); sleep(1)
    XCTAssertTrue(app.buttons["Album 2, Artist Name"].exists, "grid")
    app.terminate(); app.launch(); sleep(2); XCTAssertTrue(app.buttons["Show albums as a shelf"].exists, "remembered")
    app.buttons["Show albums as a shelf"].tap(); sleep(1); XCTAssertEqual(value, "No record pulled out")
  }
  func button(_ l: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", l)).firstMatch }
  func disc() -> [Int] {
    let f = button("Play").frame, img = XCUIScreen.main.screenshot().image.cgImage!, a = area
    return pixel(img, 0.33, (f.minY - 62 - a.minY) / a.height) }
  func drag(_ y0: CGFloat, _ y1: CGFloat, _ v: CGFloat = 900, _ hold: TimeInterval = 0) { let o = app.coordinate(withNormalizedOffset: .zero), x = app.frame.width / 2
    o.withOffset(CGVector(dx: x, dy: y0)).press(forDuration: 0.05, thenDragTo: o.withOffset(CGVector(dx: x, dy: y1)), withVelocity: XCUIGestureVelocity(v), thenHoldForDuration: hold); sleep(2) }
  func testDrawer() {
    let H = app.frame.height
    let handle = button("Open shelves").frame
    XCTAssertTrue(handle.minY > H * 0.75 && handle.minY < H - 100, "closed handle \(handle) of \(H)")
    XCTAssertTrue(button("Play").frame.maxY < handle.minY + 2, "player above drawer \(button("Play").frame)")
    drag(H * 0.72, H * 0.3)
    XCTAssertTrue(button("Close shelves").exists, "swipe up opens")
    XCTAssertTrue(button("Close shelves").frame.minY < 100, "open at top \(button("Close shelves").frame)")
    XCTAssertFalse(button("Play").exists, "home hidden for VoiceOver")
    drag(H * 0.3, H * 0.75); XCTAssertTrue(button("Open shelves").exists, "swipe down closes")
    drag(H * 0.72, H * 0.68, 100, 0.5); XCTAssertTrue(button("Open shelves").exists, "slow nudge returns")
    if button("Open shelves").exists { XCTAssertTrue(abs(button("Open shelves").frame.minY - handle.minY) < 2, "nudge position") }
    drag(H * 0.72, H * 0.64, 1500, 0); XCTAssertTrue(button("Close shelves").exists, "flick opens")
    if button("Close shelves").exists { button("Close shelves").tap(); sleep(2) }
    XCTAssertTrue(button("Open shelves").exists, "tap closes")
    button("Open shelves").tap(); sleep(2); XCTAssertTrue(button("Close shelves").exists, "tap opens")
    button("Shelf 2").tap(); sleep(2)
    XCTAssertTrue(button("Back to shelves").exists, "inside shelf"); XCTAssertEqual(value, "No record pulled out")
    button("Show albums as a grid").tap(); sleep(1)
    button("Album 5, Artist Name").tap(); sleep(2)
    XCTAssertTrue(button("Peel").exists, "grid opens the page"); back()
    XCTAssertTrue(button("Close shelves").exists && button("Back to shelves").exists, "returns to the shelf")
    button("Show albums as a shelf").tap(); sleep(2); button("Back to shelves").tap(); sleep(2)
    button("Close shelves").tap(); sleep(2)
    button("Open shelves").tap(); sleep(2); button("Shelf 3").tap(); sleep(2); button("Back to shelves").tap(); sleep(2)
    XCTAssertTrue(button("Shelf 3").exists && button("Close shelves").exists, "back stays open")
  }
  func back() { app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(2) }
  func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)) }
  func song(_ n: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT label BEGINSWITH 'More'", n)).firstMatch }
  func color(_ x: CGFloat, _ y: CGFloat) -> [Int] {
    let img = XCUIScreen.main.screenshot().image.cgImage!, k = CGFloat(img.width) / app.frame.width
    var d = [UInt8](repeating: 0, count: 4)
    let c = CGContext(data: &d, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.draw(img, in: CGRect(x: -Int(x * k), y: Int(y * k) - img.height + 1, width: img.width, height: img.height)); return d.prefix(3).map(Int.init) }
  func pull(_ share: CGFloat, _ hold: TimeInterval) {
    let f = button("Peel").frame
    at(f.minX + 14, f.midY).press(forDuration: 0.05, thenDragTo: at(f.minX + 14 + f.width * share, f.midY), withVelocity: 400, thenHoldForDuration: hold); sleep(2) }
  func testAlbum() {
    let W = app.frame.width, H = app.frame.height
    if button("Show albums as a grid").exists { button("Show albums as a grid").tap(); sleep(1) }
    at(W * 0.8, area.minY + 100).press(forDuration: 0.05, thenDragTo: at(W * 0.1, area.minY + 100)); sleep(2)
    button("Album 7, Artist Name").tap(); sleep(2)
    XCTAssertTrue(button("Peel").exists, "sealed"); XCTAssertFalse(button("Play album").exists, "no play while sealed")
    let sealed = button("Peel").frame
    XCTAssertTrue(abs(sealed.width - (W - 32)) < 2 && abs(sealed.height - sealed.width) < 2 && sealed.minX > 14, "sealed cover \(sealed)")
    let tab = color(sealed.minX + 4, sealed.midY - 15); XCTAssertTrue(tab[0] > 200 && tab[1] < 80, "red tab \(tab)")
    if #unavailable(iOS 26) { for n in ["Back", "More"] { let r = app.navigationBars.buttons[n].frame; XCTAssertTrue(r.width >= 36 && abs(r.width - r.height) < 10, "\(n) button \(r)")
      let inside = color(r.midX - 13, r.midY), beside = color(W / 2, r.midY); XCTAssertTrue(inside[2] > beside[2] + 12, "\(n) circle \(inside) beside \(beside)") } }
    let bar = color(W / 2, 70), low = color(4, H - 60); XCTAssertTrue(bar[0] > bar[2] + 40 && bar[0] < 215, "bar \(bar)"); XCTAssertTrue(low[0] < bar[0] && low[0] > low[2], "fades darker \(low)")
    XCTAssertTrue(app.staticTexts.matching(identifier: "Album 7").allElementsBoundByIndex.contains { $0.frame.maxY < sealed.minY && $0.frame.minX > 10 }, "title above cover")
    pull(0.2, 0.5); XCTAssertTrue(button("Peel").exists, "short pull stays sealed, still on page")
    let again = color(sealed.minX + 4, sealed.midY); XCTAssertFalse(again[0] > 200 && again[1] < 80, "tab stays pulled \(again)")
    let tabNow = color(sealed.minX + sealed.width * 0.2 + 4, sealed.midY - 15); XCTAssertTrue(tabNow[0] > 200 && tabNow[1] < 80, "tab where it was left \(tabNow)")
    let f = button("Peel").frame
    at(f.midX, f.midY).press(forDuration: 0.05, thenDragTo: at(f.midX + f.width * 0.3, f.midY), withVelocity: 400, thenHoldForDuration: 0.5); sleep(2)
    XCTAssertTrue(button("Peel").exists, "half torn")
    let tab2 = color(f.minX + f.width * 0.5 + 6, f.midY - 15); XCTAssertTrue(tab2[0] > 200 && tab2[1] < 80, "second pull carries on \(tab2)")
    at(f.midX, f.midY).press(forDuration: 0.05, thenDragTo: at(f.midX + f.width * 0.45, f.midY), withVelocity: 400, thenHoldForDuration: 0.1); sleep(3)
    XCTAssertFalse(button("Peel").exists, "peeled"); XCTAssertTrue(button("Play album").exists, "opened")
    let cover = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Cover of'")).firstMatch.frame
    XCTAssertTrue(abs(cover.width - W * 0.636) < 2, "cover shrinks \(cover)")
    let vinyl = color(cover.maxX + cover.width * 0.33, cover.midY), empty = color(W - 4, cover.midY)
    XCTAssertTrue(vinyl[0] > empty[0] + 25, "vinyl out \(vinyl) beside \(empty)")
    XCTAssertFalse(button("Previous song").isHittable, "no player yet")
    song("Song 1").tap(); sleep(6)
    print("AFTER SWIPE PLAYER \(button("Previous song").frame) hit \(button("Previous song").isHittable)")
    XCTAssertTrue(button("Pause album").exists, "playing"); do {
      let all = app.buttons.matching(NSPredicate(format: "label == 'Previous song'")).allElementsBoundByIndex
      print("AFTER SWIPE PLAYER all \(all.map { "\($0.frame) \($0.isHittable)" })")
      let bar = button("Previous song").frame
      at(bar.midX + 44, bar.midY).tap(); sleep(3); XCTAssertTrue(button("Play album").exists, "pause button in the player works")
      at(bar.midX + 44, bar.midY).tap(); sleep(3); XCTAssertTrue(button("Pause album").exists, "play button in the player works")
    }
    let p = button("Previous song").frame, gone = color(cover.maxX + cover.width * 0.33, cover.midY)
    XCTAssertTrue(abs(gone[0] - empty[0]) < 25, "sleeve empty \(gone)")
    let disc = color(W * 0.28, p.minY - 60); XCTAssertTrue(disc[0] > 140 && disc[0] > disc[2] + 60, "vinyl on turntable \(disc) bar \(p)")
    at(W * 0.5, H * 0.5).press(forDuration: 0.05, thenDragTo: at(W * 0.5, H * 0.1)); sleep(2)
    song("Song 4").tap(); sleep(2); XCTAssertTrue(app.staticTexts["Song 4, Artist Name"].exists, "song changes")
    at(2, H * 0.4).press(forDuration: 0.05, thenDragTo: at(W * 0.9, H * 0.4)); sleep(2)
    XCTAssertTrue(button("Open shelves").exists, "swipe back"); if !button("Open shelves").exists { back() }
    XCTAssertTrue(app.staticTexts["Song 4, Artist Name"].exists && button("Pause").exists, "home turntable: \(app.staticTexts.allElementsBoundByIndex.map { $0.label }.filter { $0.contains(",") }) pause \(button("Pause").exists)")
    button("Album 7, Artist Name").tap(); sleep(2)
    XCTAssertTrue(button("Pause album").exists && !button("Peel").exists, "open, on turntable")
    button("Pause album").tap(); sleep(1); XCTAssertTrue(button("Play album").exists, "pause"); back()
    button("Album 8, Artist Name").tap(); sleep(2); XCTAssertTrue(button("Peel").exists, "another is sealed")
    app.terminate(); app.launch(); sleep(3)
    at(W * 0.8, area.minY + 100).press(forDuration: 0.05, thenDragTo: at(W * 0.1, area.minY + 100)); sleep(2)
    button("Album 7, Artist Name").tap(); sleep(2); XCTAssertTrue(button("Peel").exists, "demo: sealed again"); back()
    button("Show albums as a shelf").tap(); sleep(1)
  }
  func testLine() {
    for v in ["A", "J"] {
      app.terminate(); app.launchEnvironment["VARIANT"] = v; app.launch(); sleep(3)
      if button("Show albums as a grid").exists { button("Show albums as a grid").tap(); sleep(1) }
      button("Album 2, Artist Name").tap(); sleep(2)
      let img = XCUIScreen.main.screenshot().image.cgImage!, k = CGFloat(img.width) / app.frame.width, w = img.width, h = Int(150 * k)
      var d = [UInt8](repeating: 0, count: w * h * 4)
      let c = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      c.draw(img, in: CGRect(x: 0, y: h - img.height, width: img.width, height: img.height))
      let col = (Int(70 * k)..<Int(130 * k)).map { Int(d[($0 * w + w / 2) * 4 + 1]) }
      var jump = 0, at = 0; for q in 1..<col.count where abs(col[q] - col[q - 1]) > jump { jump = abs(col[q] - col[q - 1]); at = q }
      var white = 0, black = 0
      for y in 0..<Int(50 * k) { for x in 0..<Int(120 * k) { let g = d[(y * w + x) * 4 + 1]; if g > 235 { white += 1 }; if g < 20 { black += 1 } } }
      print("AFTER SWIPE LINE \(v) biggest step \(jump) at \(70 + CGFloat(at) / k) clock white \(white) black \(black) range \(col.min()!)-\(col.max()!)")
      if v == "A" { XCTAssertLessThan(jump, 4, "line under the buttons"); XCTAssertTrue(white > 100 || black > 100, "clock can be read") } else { XCTAssertTrue(white > 100 && black < 20, "clock is white on a darker page") }
    }
  }
  func testPlastic() {
    if button("Show albums as a grid").exists { button("Show albums as a grid").tap(); sleep(1) }
    let a = button("Album 8, Artist Name")
    for _ in 0..<4 where !(a.exists && a.isHittable) { at(app.frame.width * 0.8, area.minY + 100).press(forDuration: 0.05, thenDragTo: at(app.frame.width * 0.1, area.minY + 100)); sleep(2) }
    a.tap(); sleep(2)
    let f = button("Peel").frame, fold = color(f.minX + f.width * 0.665, f.minY + f.height * 0.8), flat = color(f.minX + f.width * 0.5, f.minY + f.height * 0.8)
    print("AFTER SWIPE PLASTIC fold \(fold) flat \(flat) cover \(f)")
    XCTAssertTrue(fold[0] > flat[0] + 30, "plastic shows: \(fold) \(flat)")
    let spot = (f.minX + f.width * 0.08, f.minY + f.height * 0.38), wrapped = color(spot.0, spot.1)
    at(f.minX + 14, f.midY).press(forDuration: 0.05, thenDragTo: at(f.minX + 14 + f.width * 0.55, f.midY), withVelocity: 400, thenHoldForDuration: 0.5); sleep(1)
    let bare = color(spot.0, spot.1), ahead = color(f.minX + f.width * 0.665, f.minY + f.height * 0.8)
    print("AFTER SWIPE TEAR wrapped \(wrapped) bare \(bare) ahead \(ahead)")
    XCTAssertTrue(wrapped[0] > bare[0] + 25, "cover is bare behind the finger \(wrapped) \(bare)")
    XCTAssertTrue(ahead[0] > flat[0] + 25, "plastic still on ahead \(ahead)")
    back(); a.tap(); sleep(2)
    let whole = color(spot.0, spot.1); XCTAssertTrue(abs(whole[0] - wrapped[0]) < 12, "wrapped again after leaving \(whole)")
  }
  func testPlayer() {
    let name = { (n: String) in self.app.staticTexts["\(n), Olivia Rodrigo"].exists }
    XCTAssertTrue(name("the cure")); button("Next song").tap(); sleep(1); XCTAssertTrue(name("Song 2"), "next")
    button("Previous song").tap(); sleep(1); XCTAssertTrue(name("the cure"), "previous")
    button("Play").tap(); sleep(1); XCTAssertTrue(button("Pause").exists, "play")
  }
  func testConnect() {
    app.terminate(); app.launchEnvironment["REAL"] = "1"; app.launch(); sleep(3)
    print("AFTER SWIPE CONNECT 1 \(app.staticTexts.allElementsBoundByIndex.map { $0.label }) \(app.buttons.allElementsBoundByIndex.map { $0.label })")
    let b = app.buttons["Connect Apple Music"]; XCTAssertTrue(b.exists, "asks to connect"); if b.exists { b.tap() }
    let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard"), a = sb.alerts.firstMatch
    if a.waitForExistence(timeout: 25) { print("AFTER SWIPE CONNECT 2 \(a.label) \(a.staticTexts.allElementsBoundByIndex.map { $0.label }) \(a.buttons.allElementsBoundByIndex.map { $0.label })"); a.buttons.element(boundBy: a.buttons.count - 1).tap(); sleep(4) }
    print("AFTER SWIPE CONNECT 3 \(app.staticTexts.allElementsBoundByIndex.map { $0.label }) state \(app.state.rawValue)")
    XCTAssertTrue(app.staticTexts["No albums yet"].exists || app.staticTexts["Vinyyl can't see your music"].exists || button("Open shelves").exists, "explains or shows albums")
  }
  func testCovers() {
    // The number of one song in Apple's catalogue, looked up the way the app does.
    let q = URL(string: "https://itunes.apple.com/search?term=playboi+carti+king+vamp&entity=song&limit=1&country=US")!
    let text = (try? String(contentsOf: q, encoding: .utf8)) ?? "none"
    let id = text.range(of: "\"trackId\":").map { String(text[$0.upperBound...].prefix { $0.isNumber }) } ?? ""
    print("AFTER SWIPE COVERS answer \(text.count) id \(id)")
    if button("Show albums as a shelf").exists {} else { button("Show albums as a grid").tap(); sleep(1) }
    app.terminate(); app.launchEnvironment["ONLINE"] = id; app.launch(); sleep(20)
    let titles = ["SOUR", "The Life of Pablo", "The Forever Story", "Whole Lotta Red"]
    for n in titles { let f = button(n).frame
      let c = [(0.15, 0.15), (0.5, 0.3), (0.5, 0.7), (0.85, 0.85)].map { color(f.minX + f.width * $0.0, f.minY + f.height * 0.9 * $0.1) }
      let flat = c.allSatisfy { max($0[0], $0[1], $0[2]) - min($0[0], $0[1], $0[2]) < 4 && $0[0] > 120 && $0[0] < 215 }
      print("AFTER SWIPE COVERS \(n) \(c)"); XCTAssertFalse(flat, "\(n) is still grey \(c)") }
    for n in ["SOUR", "The Beatles (The White Album)"] {
      let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", n)).firstMatch
      if !b.exists { app.swipeLeft(); sleep(1) }
      if !b.isHittable { at(app.frame.width * 0.8, area.minY + 100).press(forDuration: 0.05, thenDragTo: at(app.frame.width * 0.1, area.minY + 100)); sleep(2) }
      b.tap(); sleep(10)
      let W = app.frame.width, top = color(W / 2, 70), low = color(4, app.frame.height - 60)
      let long = app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES '(?s).{60,}'"))
      let about = long.firstMatch.waitForExistence(timeout: 30) ? [long.firstMatch.label] : []
      print("AFTER SWIPE STORY \(n) top \(top) low \(low) about \(about.map { String($0.prefix(90)) }) wiki \(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Wikipedia'")).count)")
      XCTAssertFalse(about.isEmpty, "\(n) has a description")
      if n != "SOUR" { XCTAssertTrue(top.min()! > 250 && low.min()! > 250, "white page \(top) \(low)") } else { XCTAssertTrue(top[2] > top[1] + 20 && top[2] > 140, "lilac page \(top)") }
      back(); sleep(1)
    }
    button("Show albums as a shelf").tap(); sleep(1)
  }
  func testSpin() {
    // Counts how many points on the turntable's record change between two pictures.
    func shot() -> [[Int]] { let p = button("Previous song").frame, W = app.frame.width, img = XCUIScreen.main.screenshot().image.cgImage!
      let k = CGFloat(img.width) / W; var out: [[Int]] = []
      for i in 0..<40 { let x = W * (0.2 + 0.6 * CGFloat(i) / 40), y = p.minY - 60; var d = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &d, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(img, in: CGRect(x: -Int(x * k), y: Int(y * k) - img.height + 1, width: img.width, height: img.height)); out.append(d.prefix(3).map(Int.init)) }
      return out }
    func moved() -> Int { let a = shot(); usleep(400_000); let b = shot(); return zip(a, b).filter { zip($0, $1).contains { abs($0 - $1) > 4 } }.count }
    if button("Pause").exists { button("Pause").tap(); sleep(4) }
    let still = moved(); button("Play").tap(); sleep(3); let spinning = [moved(), moved(), moved()].max()!
    button("Pause").tap(); sleep(5); let stopped = moved()
    print("AFTER SWIPE SPIN before \(still) playing \(spinning) after \(stopped)")
    XCTAssertTrue(spinning > 3 && still == 0 && stopped == 0, "spins only while playing \(still) \(spinning) \(stopped)")
  }
  func testSwitch() {
    if button("Show albums as a grid").exists { button("Show albums as a grid").tap(); sleep(2) }
    let W = app.frame.width, first = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Artist Name' OR label ENDSWITH 'Olivia Rodrigo' OR label ENDSWITH 'Vince Staples'"))
    func names() -> [String] { first.allElementsBoundByIndex.filter { $0.isHittable }.map { $0.label } }
    let before = names(); print("AFTER SWIPE SWITCH grid \(before)"); XCTAssertEqual(before.count, 4, "four covers \(before)")
    at(W * 0.8, area.minY + 100).press(forDuration: 0.05, thenDragTo: at(W * 0.1, area.minY + 100)); sleep(2)
    let second = names(); let f = button(second.first ?? "").frame
    let points = [(0.2, 0.3), (0.5, 0.5), (0.8, 0.7)].map { (f.minX + f.width * $0.0, f.minY + f.width * $0.1) }
    let was = points.map { color($0.0, $0.1) }
    button("Show albums as a shelf").tap(); sleep(3)
    XCTAssertEqual(value, "No record pulled out", "shelf is there"); XCTAssertTrue(names().isEmpty, "grid is gone")
    tap(0.5); let out = value; print("AFTER SWIPE SWITCH page 2 \(second) shelf middle \(out)"); XCTAssertTrue(second.contains(out), "same records on the shelf")
    button("Show albums as a grid").tap(); sleep(3)
    XCTAssertEqual(names(), second, "back on the same page")
    let now = points.map { color($0.0, $0.1) }; print("AFTER SWIPE SWITCH colors \(was) \(now)")
    for (a, b) in zip(was, now) { XCTAssertTrue(zip(a, b).allSatisfy { abs($0 - $1) < 6 }, "covers look the same \(a) \(b)") }
    // Tapping again halfway must still end well.
    button("Show albums as a shelf").tap(); button("Show albums as a grid").tap(); sleep(3)
    XCTAssertEqual(names(), second, "turned around")
    button(second[0]).tap(); sleep(2); XCTAssertTrue(button("Peel").exists, "covers still open"); back()
    button("Show albums as a shelf").tap(); sleep(2); XCTAssertEqual(value, "No record pulled out")
  }
  func rgb(_ img: CGImage, _ x: CGFloat, _ y: CGFloat) -> [Int] {
    let k = CGFloat(img.width) / app.frame.width; var d = [UInt8](repeating: 0, count: 4)
    let c = CGContext(data: &d, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.draw(img, in: CGRect(x: -Int(x * k), y: Int(y * k) - img.height + 1, width: img.width, height: img.height)); return d.prefix(3).map(Int.init) }
  func testSmooth() {
    // Follows the dark ledge under the turntable's record while the layout changes.
    let W = app.frame.width, H = app.frame.height
    func ledge(_ img: CGImage) -> Int {
      let w = img.width, h = img.height, k = CGFloat(w) / W; var d = [UInt8](repeating: 0, count: w * h * 4)
      let c = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
      for y in Int(H * 0.6)..<Int(H * 0.9) where [0.2, 0.4, 0.6, 0.8].allSatisfy({ share in let o = (Int(CGFloat(y) * k) * w + Int(W * share * k)) * 4; return d[o..<(o + 3)].max()! < 75 }) { return y }
      return -1 }
    app.terminate(); app.launchEnvironment["VARIANT"] = "SLOW"; app.launch(); sleep(3)
    if button("Show albums as a grid").exists { button("Show albums as a grid").tap(); sleep(16) }
    for name in ["Show albums as a shelf", "Show albums as a grid"] {
      let from = ledge(XCUIScreen.main.screenshot().image.cgImage!); let f = button(name).frame
      let start = Date(); var shots: [(Double, CGImage)] = []
      at(f.midX, f.midY).tap()
      while Date().timeIntervalSince(start) < 16 { shots.append((Date().timeIntervalSince(start), XCUIScreen.main.screenshot().image.cgImage!)) }
      let path = shots.map { ledge($0.1) }, to = path.last!
      print("AFTER SWIPE SMOOTH \(name) from \(from) to \(to) path \(zip(shots, path).map { "\(Int($0.0 * 1000)):\($1)" }.joined(separator: " "))")
      XCTAssertTrue(from > 0 && to > 0 && from != to, "turntable moves \(from) \(to)")
      XCTAssertTrue(path.contains { $0 > min(from, to) + 1 && $0 < max(from, to) - 1 }, "seen halfway \(path)")
    }
  }
  func testBlink() {
    for v in ["OLD", "A"] {
      app.terminate(); app.launchEnvironment["ONLINE"] = "1708274783"; app.launchEnvironment["VARIANT"] = v; app.launch(); sleep(12)
      if button("Show albums as a grid").exists { button("Show albums as a grid").tap(); sleep(3) }
      button("The Life of Pablo").tap(); sleep(6)
      let f = button("Peel").frame, W = app.frame.width, side = W * 0.636
      let x = 16 + side + W * 0.03, y = f.minY + side / 2 - W * 0.045
      at(f.minX + 14, f.midY).press(forDuration: 0.05, thenDragTo: at(f.maxX - 4, f.midY), withVelocity: 1200, thenHoldForDuration: 0)
      let start = Date(); var shots: [(Double, CGImage)] = []
      while Date().timeIntervalSince(start) < 4.5 { shots.append((Date().timeIntervalSince(start), XCUIScreen.main.screenshot().image.cgImage!)) }
      let seen = shots.map { rgb($0.1, x, y) }, last = seen.last!
      let settled = zip(shots, seen).filter { $0.0.0 > 1.9 }.map { $0.1 }
      let odd = settled.filter { zip($0, last).contains { abs($0 - $1) > 14 } }.count
      print("AFTER SWIPE BLINK \(v) odd \(odd) of \(settled.count) seen \(zip(shots, seen).map { "\(Int($0.0 * 1000)):\($1)" }.joined(separator: " "))")
      if v == "A" { XCTAssertEqual(odd, 0, "record's picture stays") }
    }
  }

  func picture(_ name: String) {
    let full = XCUIScreen.main.screenshot().image, size = CGSize(width: 400, height: 400 * full.size.height / full.size.width)
    let format = UIGraphicsImageRendererFormat(); format.scale = 1
    let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in full.draw(in: CGRect(origin: .zero, size: size)) }
    let text = Array(small.jpegData(compressionQuality: 0.6)!.base64EncodedString())
    for (n, i) in stride(from: 0, to: text.count, by: 2000).enumerated() { print("SHOT \(name) \(n) \(String(text[i..<min(i + 2000, text.count)]))") } }
  var field: XCUIElement { app.textFields.firstMatch }
  func search(_ text: String) { button("Search").tap(); XCTAssertTrue(field.waitForExistence(timeout: 5), "field"); sleep(1); field.typeText(text) }
  func testSearch() {
    let W = app.frame.width, before = area; picture("0home")
    button("Search").tap(); XCTAssertTrue(field.waitForExistence(timeout: 5), "field appears"); sleep(2); picture("1empty")
    XCTAssertTrue(app.keyboards.firstMatch.exists, "keyboard comes up by itself")
    XCTAssertFalse(button("Profile").exists, "bar makes room")
    if app.keyboards.firstMatch.exists { XCTAssertTrue(field.frame.maxY <= app.keyboards.firstMatch.frame.minY + 2, "field above keyboard \(field.frame) \(app.keyboards.firstMatch.frame)") }
    field.typeText("olivia"); XCTAssertTrue(button("Olivia Dean").waitForExistence(timeout: 12), "suggestions"); sleep(4); picture("2typing")
    print("AFTER SWIPE SUGGEST \(app.buttons.allElementsBoundByIndex.map(\.label).prefix(40))")
    button("Olivia Rodrigo").tap(); XCTAssertTrue(button("Albums").waitForExistence(timeout: 8), "filters"); sleep(8); picture("3all")
    XCTAssertFalse(app.keyboards.firstMatch.exists, "keyboard goes away"); XCTAssertEqual(field.value as? String, "Olivia Rodrigo")
    let labels = app.buttons.allElementsBoundByIndex.map(\.label); print("AFTER SWIPE ALL \(labels.prefix(40))")
    app.swipeUp(); sleep(3); picture("4allmore"); app.swipeDown(); sleep(1)
    app.buttons["Albums"].tap(); sleep(5); picture("5albums")
    XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'SOUR'")).firstMatch.exists, "SOUR in albums")
    app.buttons["Artists"].tap(); sleep(5); picture("6artists"); XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Olivia Rodrigo'")).firstMatch.exists, "artist listed")
    app.buttons["Songs"].tap(); sleep(3); picture("7songs"); XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS ':'")).count > 3, "songs with lengths")
    app.buttons["All"].tap(); sleep(2); app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Olivia Rodrigo'")).firstMatch.tap(); sleep(8); picture("8artist")
    print("AFTER SWIPE ARTIST \(app.buttons.allElementsBoundByIndex.map(\.label).prefix(30))")
    at(W * 0.02, 400).press(forDuration: 0.05, thenDragTo: at(W * 0.9, 400)); sleep(2)
    XCTAssertTrue(field.exists && field.isHittable, "swipe goes back to the results"); XCTAssertFalse(app.keyboards.firstMatch.exists, "keyboard stays away")
    button("Home").tap(); sleep(2); picture("9home"); XCTAssertFalse(field.exists); XCTAssertTrue(button("Profile").exists, "bar is back"); XCTAssertEqual(area, before, "home didn't move")
    button("Search").tap(); sleep(2); picture("10recent"); XCTAssertTrue(button("Olivia Rodrigo").exists, "recent search"); button("Home").tap()
  }
  func testSearchSong() {
    let W = app.frame.width
    search("traitor olivia rodrigo\n"); XCTAssertTrue(app.buttons["Songs"].waitForExistence(timeout: 12)); sleep(5); app.buttons["Songs"].tap(); sleep(3)
    let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] 'traitor'")).firstMatch; XCTAssertTrue(row.exists, "song found"); print("AFTER SWIPE ROW \(row.label)"); row.tap(); sleep(5); picture("20sealed")
    XCTAssertTrue(button("Peel").exists, "sealed")
    for _ in 0..<2 where button("Peel").exists { let f = button("Peel").frame; at(f.minX + 14, f.midY).press(forDuration: 0.05, thenDragTo: at(f.maxX - 4, f.midY), withVelocity: 900, thenHoldForDuration: 0); sleep(3) }
    sleep(5); picture("21playing"); XCTAssertTrue(button("Pause album").exists, "starts by itself after peeling"); XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH[c] 'traitor'")).count > 1, "traitor in the player")
    print("AFTER SWIPE SONGS \(app.buttons.allElementsBoundByIndex.map(\.label).prefix(30))")
    at(2, app.frame.height * 0.4).press(forDuration: 0.05, thenDragTo: at(W * 0.9, app.frame.height * 0.4)); sleep(2); picture("22back"); XCTAssertTrue(app.buttons["Songs"].exists, "back to the results")
  }
  func testSearchLook() {
    XCUIDevice.shared.appearance = .dark; search("sour\n"); sleep(10); picture("30dark"); XCTAssertTrue(app.buttons["Albums"].exists)
    XCUIDevice.shared.appearance = .light
    app.terminate(); app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]; app.launch(); sleep(3)
    search("sour"); sleep(6); picture("31bigtyping"); field.typeText("\n"); sleep(5); picture("32big"); app.buttons["Albums"].tap(); sleep(3); picture("33bigalbums")
    app.launchArguments = []; app.terminate(); app.launch(); sleep(3); search("zzqqxxyy qqzz\n"); sleep(8); picture("34nothing")
  }
  func testFixes() {
    let W = app.frame.width
    func swipe(_ x: CGFloat, _ y: CGFloat) -> Bool { at(x, y).press(forDuration: 0.05, thenDragTo: at(W * 0.9, y)); sleep(2); return !app.navigationBars.buttons["Back"].exists }
    XCUIDevice.shared.appearance = .dark; app.terminate(); app.launch(); sleep(3); picture("40home")
    button("Search").tap(); XCTAssertTrue(field.waitForExistence(timeout: 5)); sleep(1); field.typeText("olivia"); sleep(8); picture("41typing")
    field.typeText(" rodrigo\n"); XCTAssertTrue(app.buttons["Albums"].waitForExistence(timeout: 12)); sleep(8); picture("42all")
    let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Olivia Rodrigo'")).firstMatch
    for (name, x, y) in [("x8", W * 0.02, 400), ("x2", 2, 400), ("x2high", 2, 250), ("x0", 0, 400), ("x15", 15, 400)] as [(String, CGFloat, CGFloat)] {
      first.tap(); sleep(5); if name == "x8" { picture("43artist") }
      let back = swipe(x, y); print("AFTER SWIPE ARTISTPAGE \(name) back \(back) buttons \(app.navigationBars.buttons.allElementsBoundByIndex.map(\.label))")
      if name != "x15" { XCTAssertTrue(back, "artist page \(name)") }
      if !back { app.navigationBars.buttons["Back"].tap(); sleep(2) } }
    app.buttons["Albums"].tap(); sleep(3); picture("44albums")
    let album = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Olivia Rodrigo'")).firstMatch
    for (name, x) in [("x8", W * 0.02), ("x2", 2)] as [(String, CGFloat)] {
      album.tap(); sleep(5); let back = swipe(x, app.frame.height * 0.4); print("AFTER SWIPE ALBUMPAGE \(name) back \(back)")
      if !back { app.navigationBars.buttons["Back"].tap(); sleep(2) } }
    XCUIDevice.shared.appearance = .light
  }
}
