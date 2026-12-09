import BackgroundTasks
import UIKit
import os

/// 一轮手动签到的后台执行时间。签到循环始终只有一份，系统回调只接管这轮的执行时间。
@MainActor
final class TiebaSignBackgroundExecution {
  private static let log = Logger(subsystem: "com.tiebalite.app", category: "manual-sign")
  private static var registeredIdentifier: String?
  private static weak var pending: TiebaSignBackgroundExecution?

  private var shortTask: UIBackgroundTaskIdentifier = .invalid
  private var continuedTask: BGTask?
  private let onInterruption: () -> Void
  private var done = 0
  private var total = 0
  private var subtitle = "正在获取关注的吧"

  init(onInterruption: @escaping () -> Void) {
    self.onInterruption = onInterruption
  }

  /// 由 didFinishLaunching 调用。按实际安装的 bundle ID 注册，兼容侧载工具重写标识符。
  static func register() {
    guard #available(iOS 26.0, *), let bundleID = Bundle.main.bundleIdentifier else { return }
    let identifier = bundleID + ".manual-sign"
    let registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: .main) { task in
      MainActor.assumeIsolated {
        guard let run = pending, let continued = task as? BGContinuedProcessingTask else {
          task.setTaskCompleted(success: false)
          return
        }
        pending = nil
        run.attach(continued)
      }
    }
    if registered { registeredIdentifier = identifier }
  }

  /// 同步保护第一笔请求。系统长任务有自己的灵动岛；关闭显示时仅申请 UIKit 短时执行。
  func begin(showProgress: Bool) -> Bool {
    shortTask = UIApplication.shared.beginBackgroundTask(withName: "一键签到") { [weak self] in
      // UIKit 在主线程同步通知即将挂起。释放断言，保留原循环供进程恢复后继续。
      MainActor.assumeIsolated { self?.endShortTask() }
    }
    guard #available(iOS 26.0, *), showProgress, let identifier = Self.registeredIdentifier else { return false }
    let request = BGContinuedProcessingTaskRequest(identifier: identifier, title: "一键签到", subtitle: subtitle)
    request.strategy = .fail
    Self.pending = self
    do {
      try BGTaskScheduler.shared.submit(request)
      return true
    } catch {
      Self.pending = nil
      Self.log.info("Continued processing unavailable: \(error.localizedDescription, privacy: .public)")
      return false
    }
  }

  @available(iOS 26.0, *)
  private func attach(_ task: BGContinuedProcessingTask) {
    continuedTask = task
    task.expirationHandler = { @Sendable [weak self] in
      DispatchQueue.main.async {
        guard let self, self.continuedTask != nil else { return }
        self.onInterruption()
        self.finish(success: false)
      }
    }
    update(done: done, total: total, name: "")
    endShortTask()
  }

  func update(done: Int, total: Int, name: String) {
    self.done = done
    self.total = total
    if total > 0 {
      subtitle = name.isEmpty ? "已处理 \(done)/\(total) 个吧" : "\(done)/\(total) · \(name)"
    }
    guard #available(iOS 26.0, *), let task = continuedTask as? BGContinuedProcessingTask else { return }
    // 首个单位对应获取列表，接下来每个单位对应一个吧。
    task.progress.totalUnitCount = Int64(total + 1)
    task.progress.completedUnitCount = total > 0 ? Int64(min(done, total) + 1) : 0
    task.updateTitle("一键签到", subtitle: subtitle)
  }

  func finish(success: Bool) {
    if Self.pending === self, let identifier = Self.registeredIdentifier {
      Self.pending = nil
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
    }
    if let task = continuedTask {
      continuedTask = nil
      task.expirationHandler = nil
      if #available(iOS 26.0, *), success, let continued = task as? BGContinuedProcessingTask {
        continued.progress.completedUnitCount = continued.progress.totalUnitCount
      }
      task.setTaskCompleted(success: success)
    }
    endShortTask()
  }

  private func endShortTask() {
    guard shortTask != .invalid else { return }
    let identifier = shortTask
    shortTask = .invalid
    UIApplication.shared.endBackgroundTask(identifier)
  }
}
