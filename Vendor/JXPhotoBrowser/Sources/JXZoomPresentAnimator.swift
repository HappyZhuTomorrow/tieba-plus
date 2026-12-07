//
//  ZoomPresentAnimator.swift
//  JXPhotoBrowser
//

import UIKit

open class JXZoomPresentAnimator: NSObject, UIViewControllerAnimatedTransitioning {
    
    open func transitionDuration(using ctx: UIViewControllerContextTransitioning?) -> TimeInterval {
        return 0.25
    }
    
    open func animateTransition(using ctx: UIViewControllerContextTransitioning) {
        let container = ctx.containerView
        let duration = transitionDuration(using: ctx)

        guard let toVC = ctx.viewController(forKey: .to) as? JXPhotoBrowserViewController,
              let toView = ctx.view(forKey: .to) else {
            ctx.completeTransition(false)
            return
        }

        // 添加目标视图并强制布局，确保 collectionView 有可见 Cell
        container.addSubview(toView)
        toView.frame = ctx.finalFrame(for: toVC)
        toView.layoutIfNeeded()
        
        // 滚动到初始位置，确保目标 Cell 可见
        toVC.scrollToInitialIndexIfNeeded()
        toVC.collectionView.layoutIfNeeded()

        // 检查前置条件：需要源缩略图视图
        // 注意：scrollToInitialIndexIfNeeded() 已将越界的 initialIndex clamp 为安全的 pageIndex，此处须用 pageIndex 避免越界崩溃
        guard let thumbnailView = toVC.delegate?.photoBrowser(toVC, thumbnailViewAt: toVC.pageIndex) else {
            fallbackToFade(toView: toView, duration: duration, ctx: ctx)
            return
        }
        
        let target = toVC.visibleCell()?.transitionImageView
        let photo = Self.transitionImage(from: thumbnailView)
        guard let image = photo.image,
              let start = Self.placement(of: thumbnailView, imageSize: image.size,
                                         mode: photo.contentMode, in: container) else {
            fallbackToFade(toView: toView, duration: duration, ctx: ctx)
            return
        }
        // 长图在终点可能已放到屏宽并贴顶，直接读取滚动视口与整张图的位置。
        let end = target.flatMap {
            Self.placement(of: $0, imageSize: $0.image?.size ?? image.size, mode: $0.contentMode, in: container)
        } ?? JXZoomPlacement(imageSize: image.size, frame: container.bounds,
                             clip: container.bounds, aspectFill: false)
        guard let end else {
            fallbackToFade(toView: toView, duration: duration, ctx: ctx)
            return
        }

        let mask = UIView(frame: start.window)
        mask.clipsToBounds = true
        mask.layer.cornerRadius = thumbnailView.layer.cornerRadius
        mask.layer.cornerCurve = thumbnailView.layer.cornerCurve
        photo.contentMode = .scaleAspectFit
        photo.frame = start.image
        mask.addSubview(photo)
        container.addSubview(mask)
        toVC.delegate?.photoBrowser(toVC, setThumbnailHidden: true, at: toVC.pageIndex)
        target?.isHidden = true
        toView.alpha = 1
        toView.backgroundColor = .clear

        // 两个 frame 同步插值：窗口扩大时逐步露出原本被卡片裁掉的内容。
        UIView.animate(withDuration: duration, animations: {
            mask.frame = end.window
            photo.frame = end.image
            mask.layer.cornerRadius = 0
            toView.backgroundColor = .black
        }) { _ in
            let completed = !ctx.transitionWasCancelled
            target?.isHidden = false
            mask.removeFromSuperview()
            if !completed {
                toVC.delegate?.photoBrowser(toVC, setThumbnailHidden: false, at: toVC.pageIndex)
                toView.removeFromSuperview()
            }
            ctx.completeTransition(completed)
        }
    }

    private static func placement(of view: UIView, imageSize: CGSize, mode: UIView.ContentMode,
                                  in container: UIView) -> JXZoomPlacement? {
        var clip = container.bounds
        var parent = view.superview
        while let ancestor = parent {
            if ancestor.clipsToBounds {
                clip = clip.intersection(ancestor.convert(ancestor.bounds, to: container))
            }
            parent = ancestor.superview
        }
        return JXZoomPlacement(imageSize: imageSize, frame: view.convert(view.bounds, to: container),
                               clip: clip, aspectFill: mode == .scaleAspectFill)
    }

    private static func transitionImage(from view: UIView) -> UIImageView {
        if let source = view as? UIImageView {
            let photo = UIImageView(image: source.image)
            photo.contentMode = source.contentMode
            return photo
        }
        let renderer = UIGraphicsImageRenderer(bounds: view.bounds)
        let snapshot = renderer.image { _ in view.drawHierarchy(in: view.bounds, afterScreenUpdates: false) }
        return UIImageView(image: snapshot)
    }

    /// 降级为淡入动画
    private func fallbackToFade(toView: UIView, duration: TimeInterval, ctx: UIViewControllerContextTransitioning) {
        toView.alpha = 0
        UIView.animate(withDuration: duration, animations: {
            toView.alpha = 1
        }) { _ in
            let completed = !ctx.transitionWasCancelled
            if !completed {
                toView.alpha = 0
                toView.removeFromSuperview()
            }
            ctx.completeTransition(completed)
        }
    }
}
