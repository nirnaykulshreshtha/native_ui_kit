import SwiftUI
import UIKit

/// Presents a UIKit alert, action sheet, or menu.
@MainActor
final class DialogPresentation: NativePresentable {
  private let state: NativeViewState
  private weak var alert: UIAlertController?
  private weak var menuButton: MenuAnchorButton?
  private var answered = false

  init(state: NativeViewState) { self.state = state }

  func update() {}

  func dismiss() {
    answered = true
    alert?.dismiss(animated: true)
    menuButton?.close()
  }

  private func answer(_ index: Int) {
    guard !answered else { return }
    answered = true
    state.pressItem(index)
  }

  func present(from top: UIViewController, anchorView: UIView) {
    guard !answered, let config = state.config, let props = config.props as? WireDialogProps
    else { return }
    let anchor = anchorView.convert(
      CGPoint(
        x: props.anchorX.map { CGFloat($0) } ?? anchorView.bounds.midX,
        y: props.anchorY.map { CGFloat($0) } ?? anchorView.bounds.midY),
      to: top.view)
    if props.kind == .menu, #available(iOS 17.4, *) {
      presentMenu(props, theme: config.theme, in: top.view, at: anchor)
      return
    }

    let alert = UIAlertController(
      title: props.title, message: props.message,
      preferredStyle: props.kind == .alert ? .alert : .actionSheet)
    for (index, item) in props.actions.enumerated() {
      let style: UIAlertAction.Style =
        item.isCancel ? .cancel : item.destructive ? .destructive : .default
      let action = UIAlertAction(title: item.title, style: style) { [weak self] _ in
        self?.answer(index)
      }
      action.isEnabled = item.enabled
      alert.addAction(action)
    }
    if props.kind != .alert, !props.actions.contains(where: \.isCancel) {
      alert.addAction(
        UIAlertAction(title: systemString("Cancel"), style: .cancel) { [weak self] _ in
          self?.answer(-1)
        })
    }
    alert.view.tintColor = config.theme.accentColorArgb.map { UIColor(colorFromArgb($0)) }
    alert.overrideUserInterfaceStyle = config.theme.interfaceStyle
    if let popover = alert.popoverPresentationController {
      popover.sourceView = top.view
      popover.sourceRect = CGRect(origin: anchor, size: .zero)
      popover.permittedArrowDirections = props.anchorX == nil ? [] : .any
    }
    self.alert = alert
    top.present(alert, animated: true)
  }

  @available(iOS 17.4, *)
  private func presentMenu(
    _ props: WireDialogProps, theme: WireThemeContext, in view: UIView, at anchor: CGPoint
  ) {
    let button = MenuAnchorButton(
      frame: CGRect(origin: anchor, size: CGSize(width: 1, height: 1)))
    button.applyNativeTheme(theme)
    button.overrideUserInterfaceStyle = theme.interfaceStyle
    button.isAccessibilityElement = false
    button.onEnd = { [weak self] in self?.answer(-1) }
    var sections: [[UIMenuElement]] = [[]]
    for (index, item) in props.actions.enumerated() {
      if item.dividerBefore { sections.append([]) }
      sections[sections.count - 1].append(
        menuAction(item) { [weak self] in self?.answer(index) })
    }
    button.menu = UIMenu(children: sections.map { UIMenu(options: .displayInline, children: $0) })
    button.showsMenuAsPrimaryAction = true
    view.addSubview(button)
    menuButton = button
    button.performPrimaryAction()
  }
}

/// Menu entry for [item].
@MainActor
func menuAction(_ item: WireMenuItem, action: @escaping @MainActor () -> Void) -> UIAction {
  var attributes: UIMenuElement.Attributes = []
  if item.destructive { attributes.insert(.destructive) }
  if !item.enabled { attributes.insert(.disabled) }
  return UIAction(
    title: item.title, subtitle: item.subtitle, image: symbolImage(item.icon),
    attributes: attributes, state: item.checked ? .on : .off
  ) { _ in action() }
}

/// Invisible point a menu opens from.
@MainActor
private final class MenuAnchorButton: UIButton {
  var onEnd: (@MainActor () -> Void)?

  /// It exists for the menu, never for a finger on the page below.
  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { false }

  func close() {
    onEnd = nil
    contextMenuInteraction?.dismissMenu()
    removeFromSuperview()
  }

  override func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    willEndFor configuration: UIContextMenuConfiguration,
    animator: (any UIContextMenuInteractionAnimating)?
  ) {
    super.contextMenuInteraction(interaction, willEndFor: configuration, animator: animator)
    // The chosen action runs first, so this only reports a dismissal.
    let finish: @MainActor () -> Void = { [weak self] in
      self?.onEnd?()
      self?.removeFromSuperview()
    }
    if let animator {
      animator.addCompletion { finish() }
    } else {
      finish()
    }
  }
}
