import UIKit
import XCTest
@testable import TiebaNative

private final class DockScrollView: UIScrollView {
  var simulatesDrag = false
  var simulatesDeceleration = false
  override var isDragging: Bool { simulatesDrag }
  override var isDecelerating: Bool { simulatesDeceleration }
}

final class ThreadDockTests: XCTestCase {
  @MainActor
  func testRightDockStaysStillOnAppearanceAndFollowsUserScrolling() {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let dock = TiebaThreadFloatingBar()
    dock.translatesAutoresizingMaskIntoConstraints = false
    window.addSubview(dock)
    dock.position(onRight: true)
    window.layoutIfNeeded()
    dock.playEntranceIfNeeded()
    XCTAssertNil(dock.layer.animation(forKey: "tieba.floating.visibility"))

    let scroll = DockScrollView(frame: window.bounds)
    scroll.contentSize = CGSize(width: window.bounds.width, height: 2400)
    scroll.contentInsetAdjustmentBehavior = .never
    scroll.contentInset.top = 96
    func move(to y: CGFloat) {
      scroll.contentOffset.y = y
      dock.handleScroll(scroll)
    }
    move(to: -96)
    scroll.simulatesDrag = true
    move(to: -75)
    XCTAssertGreaterThan(dock.layer.transform.m41, 0, "从楼主正文或图片开始向下读时应立即响应")
    move(to: -92)
    XCTAssertTrue(CATransform3DIsIdentity(dock.layer.transform))
    scroll.simulatesDrag = false
    move(to: 60)
    move(to: 240)
    XCTAssertTrue(CATransform3DIsIdentity(dock.layer.transform), "自动定位楼层时竖栏应留在原位")
    scroll.simulatesDrag = true
    move(to: 240)
    move(to: 270)
    XCTAssertGreaterThan(dock.layer.transform.m41, 0)
    XCTAssertEqual(dock.layer.transform.m42, 0)
    scroll.simulatesDrag = false
    scroll.simulatesDeceleration = true
    move(to: 230)
    XCTAssertTrue(CATransform3DIsIdentity(dock.layer.transform))
    move(to: 275)
    XCTAssertGreaterThan(dock.layer.transform.m41, 0)
    scroll.simulatesDeceleration = false
    move(to: -96)
    XCTAssertTrue(CATransform3DIsIdentity(dock.layer.transform), "回顶时应显示竖栏")
  }

  @MainActor
  func testBackButtonUsesNavigationPressFeedbackAndReturnsOnce() throws {
    let host = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let dock = TiebaThreadFloatingBar()
    dock.translatesAutoresizingMaskIntoConstraints = false
    host.addSubview(dock)
    dock.position(onRight: true)
    host.layoutIfNeeded()
    let stack = try XCTUnwrap(dock.subviews.compactMap { $0 as? UIStackView }.first)
    let back = try XCTUnwrap(stack.arrangedSubviews.compactMap { $0 as? UIButton }.first {
      $0.accessibilityLabel == "返回上一级"
    })
    let installed = try XCTUnwrap(back.gestureRecognizers?.compactMap { $0 as? UILongPressGestureRecognizer }.first)
    XCTAssertEqual(installed.minimumPressDuration, 0)
    XCTAssertFalse(installed.cancelsTouchesInView)
    TiebaChrome.applyChromePress(on: back, at: CGPoint(x: back.bounds.midX, y: back.bounds.midY))
    XCTAssertTrue(TiebaChrome.pressDedup.withLock { $0.lastControl === back })
    var returns = 0
    dock.onAction = { if case .back = $0 { returns += 1 } }
    back.sendActions(for: .touchUpInside)
    XCTAssertEqual(returns, 1)
  }

  @MainActor
  func testHeartUsesItsSymbolSizeWithAndWithoutACount() throws {
    let host = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let dock = TiebaThreadFloatingBar()
    dock.translatesAutoresizingMaskIntoConstraints = false
    host.addSubview(dock)
    dock.position(onRight: true)
    host.layoutIfNeeded()
    for liked in [false, true] {
      dock.configure(hasAgree: liked, zanNum: liked ? 251 : 0, isCollected: false, palette: .default)
      dock.layoutIfNeeded()
      let heart = try XCTUnwrap(dock.subviews.compactMap { $0 as? UIImageView }.first)
      let symbol = try XCTUnwrap(heart.image)
      XCTAssertEqual(heart.bounds.width, symbol.size.width, accuracy: 1)
      XCTAssertEqual(heart.bounds.height, symbol.size.height, accuracy: 1)
      if liked {
        let count = try XCTUnwrap(dock.subviews.compactMap { $0 as? UILabel }.first)
        XCTAssertFalse(count.isHidden)
        XCTAssertLessThan(heart.frame.maxY, count.frame.minY)
      }
    }
  }
}
