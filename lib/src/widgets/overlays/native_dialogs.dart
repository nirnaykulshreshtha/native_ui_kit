import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../bridge/messages.g.dart';
import '../../catalog/capabilities.dart';
import '../../platform/native_component.dart';
import '../../platform/native_presentation.dart';
import '../../tokens/native_tokens.dart';
import '../actions/native_actions.dart';
import '../native_platform_options.dart';

/// One button of a native dialog.
@immutable
class NativeDialogAction<T> {
  /// Creates a dialog button that completes the dialog with [value].
  const NativeDialogAction({
    required this.label,
    this.value,
    this.icon,
    this.isCancel = false,
    this.destructive = false,
    this.enabled = true,
  });

  /// Button text.
  final String label;

  /// Result of the dialog when this button is chosen.
  final T? value;

  /// Leading icon. Android action sheets show it; a UIKit alert has no place
  /// for one.
  final NativeIconToken? icon;

  /// Whether this is the cancel button.
  final bool isCancel;

  /// Whether the action is destructive.
  final bool destructive;

  /// Whether the button can be chosen.
  final bool enabled;
}

/// Shows a system alert: `UIAlertController` on iOS, Material 3 `AlertDialog`
/// on Android. Completes with the chosen action's value, or null when
/// dismissed.
Future<T?> showNativeDialog<T>({
  required BuildContext context,
  required List<NativeDialogAction<T>> actions,
  String? title,
  String? message,
  NativeDialogAndroidOptions? android,
  bool dismissible = true,
}) => _show<T>(
  context,
  WireDialogKind.alert,
  actions,
  title: title,
  message: message,
  icon: isAndroidTarget ? android?.icon : null,
  dismissible: dismissible,
);

/// Shows choices from the bottom edge: an action sheet on iOS, a
/// `ModalBottomSheet` list on Android. Null when dismissed.
Future<T?> showNativeActionSheet<T>({
  required BuildContext context,
  required List<NativeDialogAction<T>> actions,
  String? title,
  String? message,
}) => _show<T>(
  context,
  WireDialogKind.actionSheet,
  actions,
  title: title,
  message: message,
);

Future<T?> _show<T>(
  BuildContext context,
  WireDialogKind kind,
  List<NativeDialogAction<T>> actions, {
  String? title,
  String? message,
  NativeIconToken? icon,
  bool dismissible = true,
}) {
  assert(actions.isNotEmpty, 'A dialog needs at least one action.');
  return _present<T>(
    context,
    WireDialogProps(
      kind: kind,
      title: title,
      message: message,
      icon: wireIcon(icon),
      dismissible: dismissible,
      actions: <WireMenuItem>[
        for (final action in actions)
          wireMenuItem(
            NativeMenuItem(
              title: action.label,
              icon: action.icon,
              destructive: action.destructive,
              enabled: action.enabled,
            ),
            isCancel: action.isCancel,
          ),
      ],
    ),
    (index) => actions[index].value,
  );
}

/// Presents [props] and completes with [choose] of the chosen action, or null
/// when dismissed.
Future<T?> _present<T>(
  BuildContext context,
  WireDialogProps props,
  T? Function(int index) choose,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final answer = Completer<int>();
  final presentation = NativePresentation(
    context,
    componentId: NativeComponentIds.dialog,
    onEvent: (payload) {
      if (payload is WireItemPressedEvent && !answer.isCompleted) {
        answer.complete(payload.index);
      }
    },
  );
  try {
    final int index;
    if (await presentation.show(props)) {
      index = await answer.future;
    } else {
      if (!navigator.mounted) return null;
      index = await navigator.push(_FallbackRoute(props)) ?? -1;
    }
    return index >= 0 && index < props.actions.length ? choose(index) : null;
  } finally {
    presentation.dispose();
  }
}

/// Plain Flutter stand-in where no native backend exists.
class _FallbackRoute extends PopupRoute<int> {
  _FallbackRoute(this.props);

  final WireDialogProps props;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => false;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => PopScope(
    canPop: props.dismissible,
    child: _FallbackDialog(
      props: props,
      onSelect: (index) => Navigator.of(context).pop(index),
    ),
  );
}

class _FallbackDialog extends StatelessWidget {
  const _FallbackDialog({required this.props, required this.onSelect});

  final WireDialogProps props;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Center(
    child: ColoredBox(
      color: const Color(0xFFF2F2F7),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle(
          style: const TextStyle(color: Color(0xFF000000)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (props.title != null) Text(props.title!),
              if (props.message != null) Text(props.message!),
              for (final (i, action) in props.actions.indexed)
                fallbackTap(
                  action.title,
                  onTap: action.enabled ? () => onSelect(i) : null,
                ),
              if (props.dismissible)
                fallbackTap('✕', onTap: () => onSelect(-1)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Opens a native menu at [position], in global coordinates.
///
/// One menu can serve a button and a long press this way, without a platform
/// view for every row of a list.
Future<void> showNativeMenu({
  required BuildContext context,
  required List<NativeMenuItem> items,
  required Offset position,
}) async {
  assert(items.isNotEmpty, 'A menu needs at least one item.');
  final chosen = await _present<NativeMenuItem>(
    context,
    WireDialogProps(
      kind: WireDialogKind.menu,
      actions: items.map(wireMenuItem).toList(),
      dismissible: true,
      anchorX: position.dx,
      anchorY: position.dy,
    ),
    (index) => items[index],
  );
  if (chosen != null && chosen.enabled) chosen.onSelected?.call();
}

/// Opens a native menu when its [child] is pressed for a moment.
class NativeContextMenu extends StatelessWidget {
  /// Creates a context menu region.
  const NativeContextMenu({
    super.key,
    required this.items,
    required this.child,
  });

  /// Menu entries.
  final List<NativeMenuItem> items;

  /// Content that reacts to the long press.
  final Widget child;

  void _open(BuildContext context, Offset position) {
    HapticFeedback.mediumImpact();
    showNativeMenu(context: context, items: items, position: position);
  }

  void _openAtCenter(BuildContext context) {
    final box = context.findRenderObject()! as RenderBox;
    _open(context, box.localToGlobal(box.size.center(Offset.zero)));
  }

  @override
  Widget build(BuildContext context) => Semantics(
    onLongPress: () => _openAtCenter(context),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onLongPressStart: (details) => _open(context, details.globalPosition),
      onSecondaryTapUp: (details) => _open(context, details.globalPosition),
      child: child,
    ),
  );
}
