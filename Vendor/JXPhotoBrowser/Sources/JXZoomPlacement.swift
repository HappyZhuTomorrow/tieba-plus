#if canImport(CoreGraphics)
import CoreGraphics
#else
import Foundation
#endif

/// window 是容器内可见的取景区域，image 是完整位图相对于该区域的位置。
struct JXZoomPlacement {
    let window: CGRect
    let image: CGRect

    init?(imageSize: CGSize, frame: CGRect, clip: CGRect, aspectFill: Bool) {
        guard imageSize.width > 0, imageSize.height > 0, !frame.isEmpty, !clip.isEmpty else { return nil }
        let xScale = frame.width / imageSize.width
        let yScale = frame.height / imageSize.height
        let scale = aspectFill ? max(xScale, yScale) : min(xScale, yScale)
        let width = imageSize.width * scale
        let height = imageSize.height * scale
        let fullImage = CGRect(x: frame.midX - width / 2, y: frame.midY - height / 2,
                               width: width, height: height)
        let visible = fullImage.intersection(frame).intersection(clip)
        guard !visible.isNull, !visible.isEmpty else { return nil }
        window = visible
        image = fullImage.offsetBy(dx: -visible.minX, dy: -visible.minY)
    }
}
