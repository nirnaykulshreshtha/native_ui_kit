import SwiftUI
import UIKit

/// Something the system presents over the app on behalf of one Dart call.
@MainActor
protocol NativePresentable: AnyObject {
  /// Puts it on screen above [top]. [anchorView] is Flutter's view, which Dart's
  /// coordinates refer to.
  func present(from top: UIViewController, anchorView: UIView)

  /// Takes new content while it is on screen.
  func update()

  /// Takes it off the screen without reporting anything.
  func dismiss()
}

/// Dialogs, menus, and sheets of one Flutter engine.
///
/// They are presented by the app's own view controller. No platform view or
/// Flutter route stands behind them, so touches reach the page again as soon as
/// UIKit lets them through.
@MainActor
final class NativePresentations {
  private let hostViewController: @MainActor () -> UIViewController?
  private var open: [String: any NativePresentable] = [:]

  init(hostViewController: @escaping @MainActor () -> UIViewController?) {
    self.hostViewController = hostViewController
  }

  static func handles(_ props: WireComponentProps) -> Bool {
    props is WireDialogProps || props is WireSheetProps
  }

  /// Presents what [state] describes, or updates it.
  func show(_ state: NativeViewState) -> Bool {
    if let current = open[state.viewId] {
      current.update()
      return true
    }
    guard flutterController() != nil else { return false }
    let next: any NativePresentable =
      state.config?.props is WireSheetProps
      ? SheetPresentation(state: state) : DialogPresentation(state: state)
    open[state.viewId] = next
    present(next, viewId: state.viewId)
    return true
  }

  func dismiss(viewId: String) {
    open.removeValue(forKey: viewId)?.dismiss()
  }

  func dismissAll() {
    let all = Array(open.values)
    open.removeAll()
    all.forEach { $0.dismiss() }
  }

  private func present(_ next: any NativePresentable, viewId: String) {
    // Dart may have closed it while it waited for its turn.
    guard open[viewId] === next, let host = flutterController() else { return }
    var top = host.view.window?.rootViewController ?? host
    while let presented = top.presentedViewController {
      if presented.isBeingDismissed || presented.isBeingPresented {
        // UIKit refuses to present during another transition.
        let retry: @MainActor () -> Void = { [weak self] in
          self?.present(next, viewId: viewId)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
          MainActor.assumeIsolated { retry() }
        }
        return
      }
      top = presented
    }
    next.present(from: top, anchorView: host.view)
  }

  private func flutterController() -> UIViewController? {
    if let host = hostViewController(), host.viewIfLoaded?.window != nil { return host }
    return UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first(where: \.isKeyWindow)?
      .rootViewController
  }
}

extension WireThemeContext {
  var interfaceStyle: UIUserInterfaceStyle {
    switch brightnessOverride {
    case .light: .light
    case .dark: .dark
    case .system: .unspecified
    }
  }
}
