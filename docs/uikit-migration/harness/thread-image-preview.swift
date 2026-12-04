import Foundation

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
  }
}
