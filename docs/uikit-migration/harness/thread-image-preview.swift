import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

@main
enum ThreadImagePreviewRegression {
  static func main() {
    let first = "a0123456789abcdef0123456789abcdef0123456"
    let second = "b0123456789abcdef0123456789abcdef0123456"
    func key(_ address: String) -> TiebaImagePreviewKey {
      TiebaImagePreviewKey(URL(string: address)!)
    }

    let feed = key("https://tiebapic.baidu.com/forum/w=320/sign=one/\(first).jpg")
    let detail = key("https://imgsrc.baidu.com/forum/w=960/sign=two/\(first).jpg")
    let original = key("https://imgsa.baidu.com/forum/pic/item/\(first).jpg")
    let other = key("https://imgsa.baidu.com/forum/pic/item/\(second).jpg")
    let previews = [feed: "first", other: "second"]
    precondition(previews[detail] == "first" && previews[original] == "first")
    precondition(previews[other] == "second")
    precondition(previews[key("https://example.org/forum/pic/item/\(first).jpg")] == nil)
    precondition(previews[key("https://imgsrc.baidu.com/avatar/\(first).jpg")] == nil)
    precondition(key("https://imgsrc.baidu.com/forum/show.jpg?id=1") != key("https://imgsrc.baidu.com/forum/show.jpg?id=2"))
    print("PASS: thread preview identity across CDN variants, reordered photos and unrelated URLs")

    let screen = CGRect(x: 0, y: 0, width: 400, height: 800)
    let portrait = CGSize(width: 400, height: 720)
    let card = CGRect(x: -40, y: 200, width: 200, height: 150)
    let start = JXZoomPlacement(imageSize: portrait, frame: card, clip: screen, aspectFill: true)!
    precondition(start.window == CGRect(x: 0, y: 200, width: 160, height: 150))
    precondition(start.image == CGRect(x: -40, y: -105, width: 200, height: 360))
    let end = JXZoomPlacement(imageSize: portrait, frame: screen, clip: screen, aspectFill: false)!
    precondition(end.window == CGRect(x: 0, y: 40, width: 400, height: 720))
    precondition(end.image == CGRect(origin: .zero, size: portrait))
    let long = CGRect(x: 0, y: -120, width: 400, height: 2000)
    let scrolled = JXZoomPlacement(imageSize: long.size, frame: long, clip: screen, aspectFill: false)!
    precondition(scrolled.window == screen && scrolled.image == long)
    precondition(JXZoomPlacement(imageSize: portrait, frame: card, clip: .zero, aspectFill: true) == nil)
    print("PASS: clipped card, uncropped portrait and scrolled long-image zoom endpoints")
  }
}
