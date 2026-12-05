import UIKit
import XCTest
@testable import TiebaNative

final class NavigationHistoryTests: XCTestCase {
  @MainActor
  func testCompactStackNamesTheTabBeingReturnedTo() throws {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let navigator = TiebaNavigator.shared
    let shell = try XCTUnwrap(navigator.install(in: window) as? UINavigationController)
    let tabs = try XCTUnwrap(shell.topViewController as? TiebaMainTabBarController)
    tabs.traitOverrides.horizontalSizeClass = .compact
    navigator.navigate(.profile)
    navigator.navigate(.settings)
    XCTAssertEqual(shell.viewControllers.count, 2)
    XCTAssertEqual(tabs.navigationItem.backButtonTitle, "我的")
    XCTAssertEqual(tabs.navigationItem.backButtonDisplayMode, .minimal)

    navigator.navigate(.explore)
    navigator.navigate(.settingsAbout)
    XCTAssertEqual(tabs.navigationItem.backButtonTitle, "首页")
  }

  @MainActor
  func testForumAndThreadHistoryTitlesSurviveChromeRefresh() throws {
    let route = TiebaRoute.forum(name: "抗压背锅吧")
    let forum = TiebaRouteHostViewController(
      route: route, hostId: 1, nativeChild: TiebaNativeRouteTable.make(route)
    )
    XCTAssertEqual(forum.navigationItem.backButtonTitle, "抗压背锅吧")
    XCTAssertEqual(forum.navigationItem.title, "")

    let threadRoute = TiebaRoute.thread(id: "42")
    var snapshot = TiebaThreadSnapshot()
    snapshot.id = "42"
    snapshot.title = "列表中的帖名"
    TiebaThreadSnapshots.set(snapshot)
    let child = try XCTUnwrap(TiebaNativeRouteTable.make(threadRoute) as? TiebaThreadViewController)
    let thread = TiebaRouteHostViewController(route: threadRoute, hostId: 2, nativeChild: child)
    XCTAssertEqual(thread.navigationItem.backButtonTitle, "列表中的帖名")
    child.thread = TiebaThreadInfo()
    child.thread?.title = "  \n"
    thread.syncNativeScreenChrome()
    XCTAssertEqual(thread.navigationItem.backButtonTitle, "列表中的帖名")
    child.thread?.title = "加载后的帖名"
    thread.syncNativeScreenChrome()
    XCTAssertEqual(thread.navigationItem.backButtonTitle, "加载后的帖名")
    XCTAssertEqual(thread.navigationItem.title, "")
    XCTAssertEqual(thread.navigationItem.backButtonDisplayMode, .minimal)

    let home = TiebaRouteHostViewController(route: .explore, hostId: 0, nativeChild: UIViewController())
    let nav = UINavigationController()
    nav.setViewControllers([home, forum, thread, UIViewController()], animated: false)
    let previousPages = nav.viewControllers.dropLast().reversed()
    XCTAssertEqual(previousPages.compactMap { $0.navigationItem.backButtonTitle }, ["加载后的帖名", "抗压背锅吧", "首页"])
    nav.popToViewController(forum, animated: false)
    XCTAssertTrue(nav.topViewController === forum)
    XCTAssertEqual(nav.viewControllers.count, 2)
  }
}
