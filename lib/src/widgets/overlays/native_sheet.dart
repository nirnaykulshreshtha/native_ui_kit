import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../bridge/messages.g.dart';
import '../../catalog/capabilities.dart';
import '../../platform/native_component.dart';
import '../../platform/native_presentation.dart';
import '../../tokens/native_tokens.dart';
import '../actions/native_actions.dart';
import '../foundations/native_image.dart';

/// Heights a system sheet can rest at.
enum NativeSheetDetent {
  /// As tall as its content. iOS supports this from version 18; earlier
  /// versions use [medium] and [large].
  fit,

  /// About half the screen.
  medium,

  /// The whole screen below the status bar.
  large,
}

/// What a row of a [NativeSheetSection] shows at its end.
enum NativeSheetAccessory {
  /// Nothing.
  none,

  /// Opens another step. iOS shows a chevron; Android lists do not.
  disclosure,

  /// A choice: checkmark on iOS, radio button or checkbox on Android.
  checkmark,

  /// A switch.
  toggle,
}

/// One line of a system sheet.
@immutable
sealed class NativeSheetItem {
  const NativeSheetItem({this.id});

  /// Names the line. Set it when lines can move or disappear while the sheet
  /// is open, so that a tap reaches the line that was pressed.
  final String? id;

  WireSheetItem _wire(String id);

  void _handle(WireSheetEvent event);
}

/// A list row of a system sheet.
class NativeSheetRow extends NativeSheetItem {
  /// Creates a row.
  const NativeSheetRow({
    super.id,
    required this.title,
    this.subtitle,
    this.icon,
    this.image,
    this.trailingText,
    this.accessory = NativeSheetAccessory.none,
    this.value = false,
    this.enabled = true,
    this.destructive = false,
    this.progress,
    this.menu = const <NativeMenuItem>[],
    this.onTap,
    this.onChanged,
  });

  /// Main text.
  final String title;

  /// Text below the title.
  final String? subtitle;

  /// Leading icon.
  final NativeIconToken? icon;

  /// Leading picture, used instead of [icon].
  final NativeImageSource? image;

  /// Text at the end of the row.
  final String? trailingText;

  /// Control at the end of the row.
  final NativeSheetAccessory accessory;

  /// Whether the checkmark or switch is on.
  final bool value;

  /// Whether the row reacts.
  final bool enabled;

  /// Whether the action is destructive.
  final bool destructive;

  /// Progress from 0 to 1 below the text. Negative is indeterminate.
  final double? progress;

  /// Entries of a menu button at the end of the row.
  final List<NativeMenuItem> menu;

  /// Called when tapped.
  final VoidCallback? onTap;

  /// Called when a [NativeSheetAccessory.toggle] changes.
  final ValueChanged<bool>? onChanged;

  @override
  WireSheetItem _wire(String id) => WireSheetItem(
    id: id,
    kind: WireSheetItemKind.row,
    title: title,
    subtitle: subtitle,
    icon: wireIcon(icon),
    image: image == null ? null : wireImageSource(image!),
    trailingText: trailingText,
    accessory: switch (accessory) {
      NativeSheetAccessory.none => WireListAccessory.none,
      NativeSheetAccessory.disclosure => WireListAccessory.disclosure,
      NativeSheetAccessory.checkmark => WireListAccessory.checkmark,
      NativeSheetAccessory.toggle => WireListAccessory.toggle,
    },
    value: value,
    enabled: enabled,
    tappable: onTap != null,
    destructive: destructive,
    progress: progress,
    menu: menu.map(wireMenuItem).toList(),
    autofocus: false,
    options: const <String>[],
    selectedIndex: 0,
  );

  @override
  void _handle(WireSheetEvent event) {
    switch (event.action) {
      case WireSheetAction.pressed when enabled:
        onTap?.call();
      case WireSheetAction.toggled when enabled:
        onChanged?.call(event.value ?? false);
      case WireSheetAction.menu:
        final index = event.index ?? -1;
        if (index >= 0 && index < menu.length && menu[index].enabled) {
          menu[index].onSelected?.call();
        }
      default:
    }
  }
}

/// A text field of a system sheet.
class NativeSheetField extends NativeSheetItem {
  /// Creates a field that starts with [text]. Native owns the text while the
  /// sheet is open; follow it through [onChanged].
  const NativeSheetField({
    super.id,
    required this.label,
    this.placeholder,
    this.text = '',
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
  });

  /// Name of the field.
  final String label;

  /// Shown while the field is empty.
  final String? placeholder;

  /// Text the field starts with.
  final String text;

  /// Whether the keyboard opens for this field with the sheet.
  final bool autofocus;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard's done key is pressed.
  final ValueChanged<String>? onSubmitted;

  @override
  WireSheetItem _wire(String id) => WireSheetItem(
    id: id,
    kind: WireSheetItemKind.field,
    title: label,
    subtitle: placeholder,
    accessory: WireListAccessory.none,
    value: false,
    enabled: true,
    tappable: false,
    destructive: false,
    menu: const <WireMenuItem>[],
    text: text,
    autofocus: autofocus,
    options: const <String>[],
    selectedIndex: 0,
  );

  @override
  void _handle(WireSheetEvent event) {
    final text = event.text ?? '';
    if (event.action == WireSheetAction.textChanged) onChanged?.call(text);
    if (event.action == WireSheetAction.submitted) onSubmitted?.call(text);
  }
}

/// A segmented choice of a system sheet.
class NativeSheetSegments extends NativeSheetItem {
  /// Creates a choice between [options].
  const NativeSheetSegments({
    super.id,
    required this.label,
    required this.options,
    required this.selectedIndex,
    required this.onSelected,
  });

  /// Name of the choice, for screen readers.
  final String label;

  /// Segment labels.
  final List<String> options;

  /// Chosen segment, or -1 for none.
  final int selectedIndex;

  /// Called with the new segment.
  final ValueChanged<int> onSelected;

  @override
  WireSheetItem _wire(String id) => WireSheetItem(
    id: id,
    kind: WireSheetItemKind.segments,
    title: label,
    accessory: WireListAccessory.none,
    value: false,
    enabled: true,
    tappable: true,
    destructive: false,
    menu: const <WireMenuItem>[],
    autofocus: false,
    options: options,
    selectedIndex: selectedIndex,
  );

  @override
  void _handle(WireSheetEvent event) {
    final index = event.index ?? -1;
    if (event.action == WireSheetAction.selected &&
        index >= 0 &&
        index < options.length) {
      onSelected(index);
    }
  }
}

/// A group of lines in a system sheet.
@immutable
class NativeSheetSection {
  /// Creates a group.
  const NativeSheetSection({
    this.header,
    this.footer,
    this.multiple = false,
    required this.items,
  });

  /// Text above the group.
  final String? header;

  /// Text below the group.
  final String? footer;

  /// Whether several checkmarks can be on at once.
  final bool multiple;

  /// Lines of the group.
  final List<NativeSheetItem> items;
}

/// The main button, pinned to the bottom of a system sheet.
@immutable
class NativeSheetButton {
  /// Creates the button. It is disabled without [onPressed].
  const NativeSheetButton({
    required this.label,
    this.icon,
    this.note,
    required this.onPressed,
  });

  /// Button text.
  final String label;

  /// Leading icon.
  final NativeIconToken? icon;

  /// Small text above the button.
  final String? note;

  /// Called when pressed.
  final VoidCallback? onPressed;
}

/// Everything a system sheet shows at one moment.
@immutable
class NativeSheetContent {
  /// Creates the content.
  const NativeSheetContent({
    required this.title,
    this.subtitle,
    this.sections = const <NativeSheetSection>[],
    this.button,
    this.page = 0,
    this.onBack,
  });

  /// Title in the sheet's bar.
  final String title;

  /// Text below the title.
  final String? subtitle;

  /// Groups of lines, from top to bottom.
  final List<NativeSheetSection> sections;

  /// Main button.
  final NativeSheetButton? button;

  /// Identifies the step, in a sheet with several. A new step starts at its
  /// top and clears its fields.
  final int page;

  /// Shows a back button that calls this. Android's back gesture does too.
  final VoidCallback? onBack;
}

/// Controls an open system sheet.
class NativeSheetController<T> {
  NativeSheetController._(this._update);

  final VoidCallback _update;
  final Completer<T?> _result = Completer<T?>();

  /// Whether the sheet is still open.
  bool get isOpen => !_result.isCompleted;

  /// Builds the content again after something it shows has changed.
  void update() {
    if (isOpen) _update();
  }

  /// Closes the sheet with [result].
  void close([T? result]) {
    if (isOpen) _result.complete(result);
  }
}

/// Presents a system sheet whose content is native too:
/// `UISheetPresentationController` with a SwiftUI list on iOS, Material 3
/// `ModalBottomSheet` on Android. The system draws, drags, and dismisses it.
///
/// [builder] describes the content. Call [NativeSheetController.update] to
/// build it again, or pass [refresh] to do so whenever that notifies.
/// Completes with the value given to [NativeSheetController.close], or null
/// when the user dismisses the sheet.
///
/// Flutter draws an app into one view, so a system sheet cannot hold Flutter
/// widgets. For those, use `showNativeBottomSheet`.
Future<T?> showNativeSheet<T>({
  required BuildContext context,
  required NativeSheetContent Function(NativeSheetController<T> sheet) builder,
  List<NativeSheetDetent> detents = const <NativeSheetDetent>[
    NativeSheetDetent.fit,
  ],
  bool dismissible = true,
  Listenable? refresh,
  String closeLabel = 'Close',
  String backLabel = 'Back',
}) async {
  assert(detents.isNotEmpty, 'A sheet needs a height.');
  final navigator = Navigator.of(context, rootNavigator: true);
  late NativeSheetContent content;
  late Map<String, NativeSheetItem> items;
  late final NativeSheetController<T> controller;
  late final NativePresentation presentation;
  _FallbackSheetRoute? fallback;
  var scheduled = false;

  void onEvent(WireSheetEvent event) {
    if (!controller.isOpen) return;
    switch (event.action) {
      case WireSheetAction.dismissed:
        controller.close();
      case WireSheetAction.back:
        content.onBack?.call();
      case WireSheetAction.button:
        content.button?.onPressed?.call();
      default:
        items[event.itemId]?._handle(event);
    }
  }

  WireSheetProps build() {
    content = builder(controller);
    items = <String, NativeSheetItem>{};
    return WireSheetProps(
      title: content.title,
      subtitle: content.subtitle,
      showsBack: content.onBack != null,
      page: content.page,
      sections: <WireSheetSection>[
        for (final (s, section) in content.sections.indexed)
          WireSheetSection(
            header: section.header,
            footer: section.footer,
            multiple: section.multiple,
            items: <WireSheetItem>[
              for (final (i, item) in section.items.indexed)
                () {
                  final id = item.id ?? '${content.page}/$s/$i';
                  assert(!items.containsKey(id), 'Duplicate item id "$id".');
                  items[id] = item;
                  return item._wire(id);
                }(),
            ],
          ),
      ],
      buttonLabel: content.button?.label,
      buttonIcon: wireIcon(content.button?.icon),
      buttonEnabled: content.button?.onPressed != null,
      buttonNote: content.button?.note,
      detents: <WireSheetDetent>[
        for (final detent in detents)
          switch (detent) {
            NativeSheetDetent.fit => WireSheetDetent.fit,
            NativeSheetDetent.medium => WireSheetDetent.medium,
            NativeSheetDetent.large => WireSheetDetent.large,
          },
      ],
      dismissible: dismissible,
      closeLabel: closeLabel,
      backLabel: backLabel,
    );
  }

  Future<void> push() async {
    final props = build();
    final shown = fallback;
    if (shown != null) {
      shown.props.value = props;
      return;
    }
    if (await presentation.show(props) || !controller.isOpen) return;
    if (!navigator.mounted) return controller.close();
    final route = fallback = _FallbackSheetRoute(props, onEvent);
    unawaited(navigator.push(route).then((_) => controller.close()));
  }

  // Several changes in one turn become one update.
  void update() {
    if (scheduled) return;
    scheduled = true;
    scheduleMicrotask(() {
      scheduled = false;
      if (controller.isOpen) unawaited(push());
    });
  }

  controller = NativeSheetController<T>._(update);
  presentation = NativePresentation(
    context,
    componentId: NativeComponentIds.sheet,
    onEvent: (payload) {
      if (payload is WireSheetEvent) onEvent(payload);
    },
  );
  refresh?.addListener(update);
  try {
    unawaited(push());
    return await controller._result.future;
  } finally {
    refresh?.removeListener(update);
    presentation.dispose();
    final route = fallback;
    if (route != null && route.isActive) navigator.removeRoute(route);
  }
}

/// Plain Flutter stand-in where no native backend exists.
class _FallbackSheetRoute extends PopupRoute<void> {
  _FallbackSheetRoute(WireSheetProps props, this.onEvent)
    : props = ValueNotifier<WireSheetProps>(props);

  final ValueNotifier<WireSheetProps> props;
  final ValueChanged<WireSheetEvent> onEvent;

  @override
  Color? get barrierColor => const Color(0x52000000);

  @override
  bool get barrierDismissible => props.value.dismissible;

  @override
  String? get barrierLabel => props.value.closeLabel;

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  void dispose() {
    props.dispose();
    super.dispose();
  }

  void _send(WireSheetAction action, {String? id, int? index, bool? value}) =>
      onEvent(
        WireSheetEvent(action: action, itemId: id, index: index, value: value),
      );

  Iterable<Widget> _lines(WireSheetItem item) sync* {
    switch (item.kind) {
      case WireSheetItemKind.field:
        yield Text('${item.title}: ${item.text ?? ''}');
      case WireSheetItemKind.segments:
        for (final (i, option) in item.options.indexed) {
          yield fallbackTap(
            option,
            checked: i == item.selectedIndex,
            onTap: () => _send(WireSheetAction.selected, id: item.id, index: i),
          );
        }
      case WireSheetItemKind.row:
        final toggle = item.accessory == WireListAccessory.toggle;
        final checkable =
            toggle || item.accessory == WireListAccessory.checkmark;
        yield fallbackTap(
          item.title,
          checked: checkable ? item.value : null,
          onTap: !item.enabled
              ? null
              : toggle
              ? () => _send(
                  WireSheetAction.toggled,
                  id: item.id,
                  value: !item.value,
                )
              : item.tappable
              ? () => _send(WireSheetAction.pressed, id: item.id)
              : null,
        );
        if (item.subtitle != null) yield Text(item.subtitle!);
        for (final (i, entry) in item.menu.indexed) {
          yield fallbackTap(
            entry.title,
            onTap: entry.enabled
                ? () => _send(WireSheetAction.menu, id: item.id, index: i)
                : null,
          );
        }
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Align(
    alignment: Alignment.bottomCenter,
    child: ColoredBox(
      color: const Color(0xFFF2F2F7),
      child: DefaultTextStyle(
        style: const TextStyle(color: Color(0xFF000000)),
        child: ValueListenableBuilder<WireSheetProps>(
          valueListenable: props,
          builder: (context, props, _) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (props.showsBack)
                  fallbackTap(
                    props.backLabel,
                    onTap: () => _send(WireSheetAction.back),
                  ),
                Text(props.title),
                if (props.subtitle != null) Text(props.subtitle!),
                for (final section in props.sections) ...<Widget>[
                  if (section.header != null) Text(section.header!),
                  for (final item in section.items) ..._lines(item),
                  if (section.footer != null) Text(section.footer!),
                ],
                if (props.buttonNote != null) Text(props.buttonNote!),
                if (props.buttonLabel != null)
                  fallbackTap(
                    props.buttonLabel!,
                    onTap: props.buttonEnabled
                        ? () => _send(WireSheetAction.button)
                        : null,
                  ),
                if (props.dismissible)
                  fallbackTap(
                    props.closeLabel,
                    onTap: () => _send(WireSheetAction.dismissed),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
