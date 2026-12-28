import SwiftUI

struct NativeTextFieldView: View {
  @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 24
  @ScaledMetric(relativeTo: .body) private var fieldHeight: CGFloat = 48
  let props: WireTextFieldProps
  let onText: @MainActor (String) -> Void
  let onSubmit: @MainActor (String) -> Void
  let onFocus: @MainActor (Bool) -> Void

  @FocusState private var focused: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      if let label = props.label, props.kind != .search {
        Text(label).font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
      }
      HStack(alignment: multiline ? .top : .center, spacing: 8) {
        if let icon = props.kind == .search ? .search : props.leadingIcon {
          Image(systemName: sfSymbolName(for: icon))
            .foregroundStyle(.secondary).accessibilityHidden(true)
        }
        if let prefix = props.prefix { Text(prefix).foregroundStyle(.secondary) }
        input
          .focused($focused)
          .accessibilityLabel(props.label ?? props.placeholder ?? "")
          .accessibilityHint(props.errorText ?? props.helperText ?? "")
        if let suffix = props.suffix { Text(suffix).foregroundStyle(.secondary) }
        if props.kind == .search && !props.text.isEmpty {
          Button { onText("") } label: {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
              .frame(minWidth: 28, minHeight: 28).contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(systemString("Clear"))
        } else if let icon = props.trailingIcon {
          Image(systemName: sfSymbolName(for: icon))
            .foregroundStyle(.secondary).accessibilityHidden(true)
        }
      }
      .padding(.horizontal, plain ? 0 : 16)
      .padding(.vertical, multiline ? 10 : 0)
      .frame(minHeight: max(props.kind == .search ? fieldHeight - 8 : fieldHeight, 40))
      .modifier(
        FieldSurface(
          style: props.style, search: props.kind == .search, multiline: multiline,
          focused: focused, error: props.errorText != nil))
      .contentShape(Rectangle())
      .onTapGesture { focused = true }
      if let note = props.errorText ?? props.helperText {
        Text(note).font(.footnote)
          .foregroundStyle(props.errorText == nil ? Color.secondary : .red)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityHidden(true)
      }
    }
    .tint(props.tintArgb.map(colorFromArgb))
    .onAppear { if props.focused { focused = true } }
    .onChange(of: props.focused) { if $0 != focused { focused = $0 } }
    .onChange(of: focused) { if $0 != props.focused { onFocus($0) } }
  }

  private var multiline: Bool { props.kind == .editor }
  private var plain: Bool { props.style == .plain && props.kind != .search }

  private var text: Binding<String> {
    Binding(
      get: { props.text },
      set: { next in
        guard !props.readOnly else { return }
        let limited = props.maxLength.map { String(next.prefix(Int($0))) } ?? next
        if limited != props.text { onText(limited) }
      })
  }

  @ViewBuilder
  private var input: some View {
    let placeholder = props.placeholder ?? ""
    Group {
      if props.secure {
        SecureField(placeholder, text: text)
      } else if multiline, #available(iOS 16.0, *) {
        TextField(placeholder, text: text, axis: .vertical)
          .lineLimit(Int(props.minLines)...Int(max(props.minLines, props.maxLines)))
      } else if multiline {
        TextEditor(text: text).frame(height: CGFloat(props.minLines) * lineHeight)
      } else {
        TextField(placeholder, text: text)
      }
    }
    .textFieldStyle(.plain)
    .keyboardType(keyboard)
    .textContentType(props.secure ? .password : nil)
    .autocorrectionDisabled(!props.autocorrect || props.secure)
    .textInputAutocapitalization(capitalization)
    .submitLabel(submitLabel)
    .onSubmit { onSubmit(props.text) }
  }

  private var keyboard: UIKeyboardType {
    switch props.keyboardType {
    case .text: .default
    case .email: .emailAddress
    case .number: .numberPad
    case .decimal: .decimalPad
    case .phone: .phonePad
    case .url: .URL
    }
  }

  private var capitalization: TextInputAutocapitalization {
    switch props.capitalization {
    case .none: .never
    case .words: .words
    case .sentences: .sentences
    case .characters: .characters
    }
  }

  private var submitLabel: SubmitLabel {
    switch props.inputAction {
    case .done: .done
    case .next: .next
    case .search: .search
    case .send: .send
    case .go: .go
    case .newline: .return
    }
  }
}

/// The system's Liquid Glass on iOS 26, and its standard fill before that.
private struct FieldSurface: ViewModifier {
  let style: WireTextFieldStyle
  let search: Bool
  let multiline: Bool
  let focused: Bool
  let error: Bool

  @ViewBuilder
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: search ? 20 : 12, style: .continuous)
    if style == .plain && !search {
      content
    } else if style == .outlined {
      content.background(
        shape.strokeBorder(
          error ? Color.red : focused ? .accentColor : Color(uiColor: .separator),
          lineWidth: focused || error ? 2 : 1))
    } else if #available(iOS 26.0, *) {
      if multiline {
        let glassShape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        content
          .glassEffect(.regular.interactive(), in: glassShape)
          .overlay(glassShape.strokeBorder(error ? Color.red : .clear, lineWidth: 2))
      } else {
        content
          .glassEffect(.regular.interactive(), in: Capsule())
          .overlay(Capsule().strokeBorder(error ? Color.red : .clear, lineWidth: 2))
      }
    } else {
      content.background(
        shape.fill(Color(uiColor: .secondarySystemFill))
          .overlay(shape.strokeBorder(error ? Color.red : .clear, lineWidth: 2)))
    }
  }
}
