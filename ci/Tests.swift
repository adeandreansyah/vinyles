import XCTest
final class ShelfTests: XCTestCase {
  let app = XCUIApplication()
  override func setUp() { continueAfterFailure = true; app.launch(); sleep(3) }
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
  }
  func testFlow() {
    XCTAssertEqual(value, "No record pulled out")
    XCTAssertTrue(app.staticTexts["the cure, Olivia Rodrigo"].exists || app.staticTexts["the cure"].exists)
    tap(0.75); XCTAssertEqual(value, "Album 6, Artist Name")
    do { let img = XCUIScreen.main.screenshot().image.cgImage!
      for (x, y, w) in [(0.203, 0.36, true), (0.797, 0.36, true), (0.165, 0.36, false), (0.835, 0.36, false), (0.135, 0.45, false), (0.865, 0.45, false), (0.09, 0.36, false), (0.91, 0.36, false), (0.135, 0.08, true), (0.865, 0.08, true), (0.24, 0.36, false), (0.76, 0.36, false)] as [(CGFloat, CGFloat, Bool)] {
        let q = pixel(img, x, y); XCTAssertEqual(q.allSatisfy { $0 > 225 }, w, "open \(x) \(y) \(q)") } }
    let p = pixel(XCUIScreen.main.screenshot().image.cgImage!, 0.35, 0.2); XCTAssertTrue(p[1] > p[0], "open cover should be teal \(p)")
    tap(0.5); XCTAssertEqual(value, "No record pulled out")
    XCTAssertFalse(app.staticTexts["the cure, Olivia Rodrigo"].exists || app.staticTexts["the cure"].exists, "turntable changed")
    tap(0.5); XCTAssertEqual(value, "Album 4".isEmpty ? "" : "Cry Baby, Vince Staples")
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
    XCTAssertTrue(button("Open shelves").exists, "choosing closes drawer")
    let olive = disc(); XCTAssertTrue(olive[0] > olive[2] + 40, "olive vinyl \(olive)")
    button("Open shelves").tap(); sleep(2); XCTAssertTrue(button("Shelf 1").exists, "starts at list")
    button("Shelf 1").tap(); sleep(2); button("Show albums as a shelf").tap(); sleep(2)
    let f = shelf.frame, o = app.coordinate(withNormalizedOffset: .zero)
    let c = o.withOffset(CGVector(dx: f.midX, dy: f.minY + f.width * 0.36))
    c.tap(); sleep(2); XCTAssertEqual(value, "Cry Baby, Vince Staples"); c.tap(); sleep(2)
    XCTAssertTrue(button("Open shelves").exists, "placing closes drawer")
    let red = disc(); XCTAssertTrue(red[0] > red[1] + 80, "red vinyl \(red)")
    button("Open shelves").tap(); sleep(2); button("Shelf 3").tap(); sleep(2); button("Back to shelves").tap(); sleep(2)
    XCTAssertTrue(button("Shelf 3").exists && button("Close shelves").exists, "back stays open")
  }
}
