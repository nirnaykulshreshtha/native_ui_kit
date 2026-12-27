import SwiftUI
import UIKit

/// Presents a `UISheetPresentationController` with a SwiftUI list.
@MainActor
final class SheetPresentation: NSObject, NativePresentable,
  UIAdaptivePresentationControllerDelegate
{
  private static let fit = UISheetPresentationController.Detent.Identifier("native_ui_kit.fit")

  private let state: NativeViewState
  private var controller: UIHostingController<NativeSheetView>?
  private var contentHeight: CGFloat = 320

  init(state: NativeViewState) { self.state = state }

  func present(from top: UIViewController, anchorView: UIView) {
    guard controller == nil, let props = state.config?.props as? WireSheetProps else { return }
    let view = NativeSheetView(
      viewState: state,
      onHeight: { [weak self] in self?.setContentHeight($0) },
      onClose: { [weak self] in self?.close() })
    let controller = UIHostingController(rootView: view)
    self.controller = controller
    controller.modalPresentationStyle = .pageSheet
    controller.presentationController?.delegate = self
    if let sheet = controller.sheetPresentationController {
      sheet.detents = detents(props)
      sheet.prefersGrabberVisible = true
      // A list that opens at half height scrolls before it grows otherwise.
      sheet.prefersScrollingExpandsWhenScrolledToEdge = true
    }
    update()
    top.present(controller, animated: true)
  }

  func update() {
    guard let controller, let config = state.config, let props = config.props as? WireSheetProps
    else { return }
    controller.isModalInPresentation = !props.dismissible
    controller.overrideUserInterfaceStyle = config.theme.interfaceStyle
    controller.view.tintColor = config.theme.accentColorArgb.map { UIColor(colorFromArgb($0)) }
  }

  func dismiss() {
    controller?.presentationController?.delegate = nil
    controller?.dismiss(animated: true)
    controller = nil
  }

  /// The user's own choice to close, which Dart answers by disposing the view.
  private func close() {
    state.emit(WireSheetEvent(action: .dismissed))
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    controller = nil
    close()
  }

  private func detents(_ props: WireSheetProps) -> [UISheetPresentationController.Detent] {
    var result: [UISheetPresentationController.Detent] = []
    for detent in props.detents {
      switch detent {
      case .medium: result.append(.medium())
      case .large: result.append(.large())
      case .fit:
        // Only iOS 18 can tell how tall a list is.
        if #available(iOS 18.0, *) {
          result.append(
            .custom(identifier: Self.fit) { [weak self] context in
              min(self?.contentHeight ?? 320, context.maximumDetentValue)
            })
        } else {
          result += [.medium(), .large()]
        }
      }
    }
    return result
  }

  private func setContentHeight(_ height: CGFloat) {
    guard height > 0, abs(height - contentHeight) >= 1 else { return }
    contentHeight = height
    guard #available(iOS 16.0, *), let sheet = controller?.sheetPresentationController else {
      return
    }
    if controller?.viewIfLoaded?.window == nil || UIAccessibility.isReduceMotionEnabled {
      sheet.invalidateDetents()
    } else {
      sheet.animateChanges { sheet.invalidateDetents() }
    }
  }
}

struct NativeSheetView: View {
  @ObservedObject var viewState: NativeViewState
  let onHeight: @MainActor (CGFloat) -> Void
  let onClose: @MainActor () -> Void

  /// Text of the fields, by item. Native owns it while the sheet is open.
  @State private var texts: [String: String] = [:]
  @State private var listHeight: CGFloat = 0
  @State private var footerHeight: CGFloat = 0
  @State private var focusedOnce = false
  @FocusState private var focus: String?

  var body: some View {
    if let config = viewState.config, let props = config.props as? WireSheetProps {
      let theme = config.theme
      navigation {
        list(props)
          .modifier(ListHeightReader { height in
            listHeight = height
            report()
          })
          .safeAreaInset(edge: .bottom, spacing: 0) {
            footer(props)
              .background(
                GeometryReader { geometry in
                  Color.clear
                    .onAppear { footerHeight = geometry.size.height; report() }
                    .onChange(of: geometry.size.height) { footerHeight = $0; report() }
                })
          }
          .navigationBarTitleDisplayMode(.inline)
          .toolbar { toolbar(props) }
      }
      .modifier(OptionalTintModifier(color: theme.accentColorArgb.map(colorFromArgb)))
      .modifier(OptionalDynamicTypeModifier(fontScale: theme.fontScale))
      .modifier(OptionalLocaleModifier(localeTag: theme.localeTag))
      .environment(
        \.layoutDirection, theme.textDirection == .rtl ? .rightToLeft : .leftToRight)
      .environment(\.nativeImages, viewState.images)
    }
  }

  private func report() {
    guard listHeight > 0 else { return }
    onHeight(listHeight + footerHeight)
  }

  private func send(
    _ action: WireSheetAction, _ id: String? = nil, index: Int? = nil, value: Bool? = nil,
    text: String? = nil
  ) {
    viewState.emit(
      WireSheetEvent(
        action: action, itemId: id, index: index.map { Int64($0) }, value: value, text: text))
  }

  @ViewBuilder
  private func navigation<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
    if #available(iOS 16.0, *) {
      NavigationStack { content() }
    } else {
      NavigationView { content() }.navigationViewStyle(.stack)
    }
  }

  // MARK: Bar

  @ToolbarContentBuilder
  private func toolbar(_ props: WireSheetProps) -> some ToolbarContent {
    ToolbarItem(placement: .principal) {
      VStack(spacing: 0) {
        Text(props.title).font(.headline).lineLimit(1)
        if let subtitle = props.subtitle {
          Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
      }
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
    }
    ToolbarItem(placement: .navigationBarLeading) {
      if props.showsBack {
        Button { send(.back) } label: { Image(systemName: "chevron.backward") }
          .accessibilityLabel(props.backLabel)
      }
    }
    ToolbarItem(placement: .navigationBarTrailing) {
      if props.dismissible {
        Button(action: onClose) { Image(systemName: "xmark") }
          .accessibilityLabel(props.closeLabel)
      }
    }
  }

  // MARK: Main button

  @ViewBuilder
  private func footer(_ props: WireSheetProps) -> some View {
    if let label = props.buttonLabel {
      VStack(spacing: 8) {
        if let note = props.buttonNote {
          Text(note)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        Button { send(.button) } label: {
          HStack(spacing: 8) {
            if let icon = props.buttonIcon { Image(systemName: sfSymbolName(for: icon)) }
            Text(label)
          }
          .font(.headline)
          .frame(maxWidth: .infinity)
        }
        .modifier(ProminentButtonModifier())
        .controlSize(.large)
        .disabled(!props.buttonEnabled)
      }
      .padding(.horizontal, 20)
      .padding(.vertical, 12)
    }
  }

  // MARK: Content

  private func list(_ props: WireSheetProps) -> some View {
    ScrollViewReader { scroll in
      List {
        ForEach(Array(props.sections.enumerated()), id: \.offset) { _, section in
          Section {
            ForEach(section.items, id: \.id) { item in
              line(item, alone: section.items.count == 1).id(item.id)
            }
          } header: {
            if let header = section.header { Text(header) }
          } footer: {
            if let footer = section.footer { Text(footer) }
          }
        }
      }
      .listStyle(.insetGrouped)
      .onChange(of: props.page) { _ in
        texts = [:]
        focus = nil
        if let first = props.sections.first?.items.first?.id { scroll.scrollTo(first, anchor: .top) }
      }
    }
  }

  @ViewBuilder
  private func line(_ item: WireSheetItem, alone: Bool) -> some View {
    switch item.kind {
    case .row: row(item)
    case .field: field(item, alone: alone)
    case .segments:
      Picker(
        item.title,
        selection: Binding(
          get: { Int(item.selectedIndex) },
          set: { viewState.selectSheetSegment(item.id, $0) })
      ) {
        ForEach(Array(item.options.enumerated()), id: \.offset) { index, option in
          Text(option).tag(index)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
    }
  }

  @ViewBuilder
  private func field(_ item: WireSheetItem, alone: Bool) -> some View {
    let text = Binding(
      get: { texts[item.id] ?? item.text ?? "" },
      set: { next in
        guard next != texts[item.id] ?? item.text ?? "" else { return }
        texts[item.id] = next
        send(.textChanged, item.id, text: next)
      })
    HStack(spacing: 12) {
      if !alone {
        Text(item.title).foregroundStyle(.secondary).accessibilityHidden(true)
      }
      TextField(item.subtitle ?? item.title, text: text)
        .focused($focus, equals: item.id)
        .submitLabel(.done)
        .onSubmit { send(.submitted, item.id, text: text.wrappedValue) }
        .accessibilityLabel(item.title)
      if focus == item.id, !text.wrappedValue.isEmpty {
        Button { text.wrappedValue = "" } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(systemString("Clear"))
      }
    }
    .onAppear {
      guard item.autofocus, !focusedOnce else { return }
      focusedOnce = true
      // The field cannot take the keyboard before the sheet is up.
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { focus = item.id }
    }
  }

  @ViewBuilder
  private func row(_ item: WireSheetItem) -> some View {
    HStack(spacing: 12) {
      if item.accessory == .toggle {
        Toggle(
          isOn: Binding(
            get: { item.value }, set: { viewState.toggleSheetItem(item.id, $0) })
        ) { rowLabel(item) }
        .disabled(!item.enabled)
      } else if item.tappable {
        Button { send(.pressed, item.id) } label: {
          HStack(spacing: 12) {
            rowLabel(item)
            Spacer(minLength: 0)
            rowEnd(item)
          }
          .contentShape(Rectangle())
        }
        // Next to a menu button each part must take its own taps.
        .modifier(RowButtonModifier(shared: !item.menu.isEmpty))
        .disabled(!item.enabled)
        .accessibilityAddTraits(item.accessory == .checkmark && item.value ? .isSelected : [])
      } else {
        rowLabel(item)
        Spacer(minLength: 0)
        rowEnd(item)
      }
      if !item.menu.isEmpty {
        Menu {
          ForEach(Array(item.menu.enumerated()), id: \.offset) { index, entry in
            if entry.dividerBefore { Divider() }
            Button(role: entry.destructive ? .destructive : nil) {
              send(.menu, item.id, index: index)
            } label: {
              if let icon = entry.icon {
                Label(entry.title, systemImage: sfSymbolName(for: icon))
              } else {
                Text(entry.title)
              }
            }
            .disabled(!entry.enabled)
          }
        } label: {
          Image(systemName: "ellipsis").frame(width: 32, height: 32).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(systemString("More"))
      }
    }
  }

  // Inside a button `.secondary` is a shade of the tint, so rows name the label colors.
  private func rowLabel(_ item: WireSheetItem) -> some View {
    HStack(spacing: 12) {
      if let image = item.image {
        LoadedImage(source: image, fit: .cover)
          .frame(width: 56, height: 42)
          .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
          .accessibilityHidden(true)
      } else if let icon = item.icon {
        Image(systemName: sfSymbolName(for: icon))
          .foregroundStyle(item.destructive ? AnyShapeStyle(.red) : AnyShapeStyle(.tint))
          .frame(minWidth: 26)
          .accessibilityHidden(true)
      }
      VStack(alignment: .leading, spacing: 3) {
        Text(item.title)
          .foregroundStyle(item.destructive ? Color.red : Color.primary)
          .opacity(item.enabled ? 1 : 0.4)
        if let subtitle = item.subtitle {
          Text(subtitle).font(.subheadline).foregroundStyle(Color(.secondaryLabel))
        }
        if let progress = item.progress {
          if progress < 0 {
            ProgressView().progressViewStyle(.linear)
          } else {
            ProgressView(value: min(progress, 1))
          }
        }
      }
    }
  }

  @ViewBuilder
  private func rowEnd(_ item: WireSheetItem) -> some View {
    if let text = item.trailingText {
      Text(text).font(.subheadline).foregroundStyle(Color(.secondaryLabel))
    }
    switch item.accessory {
    case .checkmark:
      // The space stays, so that text does not move when the choice does.
      Image(systemName: "checkmark")
        .font(.body.weight(.semibold))
        .foregroundStyle(.tint)
        .opacity(item.value ? 1 : 0)
        .accessibilityHidden(true)
    case .disclosure:
      Image(systemName: "chevron.forward")
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Color(.tertiaryLabel))
        .accessibilityHidden(true)
    case .none, .toggle: EmptyView()
    }
  }
}

private struct RowButtonModifier: ViewModifier {
  let shared: Bool

  @ViewBuilder
  func body(content: Content) -> some View {
    if shared { content.buttonStyle(.borderless) } else { content }
  }
}

private struct ProminentButtonModifier: ViewModifier {
  @ViewBuilder
  func body(content: Content) -> some View {
    if #available(iOS 26.0, *) {
      content.buttonStyle(.glassProminent)
    } else {
      content.buttonStyle(.borderedProminent)
    }
  }
}

/// Reports how tall a list wants to be, its bar included.
private struct ListHeightReader: ViewModifier {
  let onHeight: @MainActor (CGFloat) -> Void

  init(_ onHeight: @escaping @MainActor (CGFloat) -> Void) { self.onHeight = onHeight }

  @ViewBuilder
  func body(content: Content) -> some View {
    if #available(iOS 18.0, *) {
      // The bottom inset is left out: the keyboard is part of it.
      content.onScrollGeometryChange(for: CGFloat.self) {
        $0.contentSize.height + $0.contentInsets.top
      } action: { _, height in
        onHeight(height)
      }
    } else {
      content
    }
  }
}
