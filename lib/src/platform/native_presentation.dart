import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../bridge/messages.g.dart';
import '../bridge/native_bridge.dart';
import '../bridge/protocol_constants.dart';
import 'native_view_host.dart';
import '../bridge/wire_mapper.dart';
import '../fallback/fallback_policy.dart';
import '../theme/native_theme.dart';

/// A dialog, menu, or sheet the platform presents over the app by itself.
///
/// It has no platform view and no Flutter route. The system blocks touches
/// while it is up and gives them back the moment it is gone, so nothing of
/// Flutter's can be left covering the page.
class NativePresentation implements NativeViewClient {
  /// Reads the theme, locale, and bridge that apply at [context].
  NativePresentation(
    BuildContext context, {
    required this.componentId,
    required this.onEvent,
  }) : _bridge =
           NativeBridgeScope.maybeOf(context) ?? PigeonNativeBridge.instance,
       _theme = NativeTheme.of(context),
       _textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr,
       _localeTag = Localizations.maybeLocaleOf(context)?.toLanguageTag(),
       _fontScale = MediaQuery.textScalerOf(context).scale(1) {
    _viewId =
        'presentation_${ui.PlatformDispatcher.instance.engineId ?? 0}_'
        '${identityHashCode(this)}_${DateTime.now().microsecondsSinceEpoch}';
  }

  /// Component ID the backend must support.
  final String componentId;

  /// Receives what the user does.
  final ValueChanged<WireEventPayload> onEvent;

  final NativePlatformBridge _bridge;
  final NativeThemeData _theme;
  final TextDirection _textDirection;
  final String? _localeTag;
  final double _fontScale;
  late final String _viewId;
  int _revision = 0;
  int _lastEventSequence = 0;
  bool _attached = false;
  bool _disposed = false;

  static const String _actionId = 'act_presentation';

  @override
  int get generation => 1;

  /// Presents [props], or updates what is presented. False means that native
  /// cannot show it.
  Future<bool> show(WireComponentProps props) async {
    final capabilities = await _bridge.getCapabilities();
    if (_disposed) return true;
    if (!capabilities.hasNativeRenderer ||
        !_bridge.supportsPlatformViews ||
        !capabilities.isCompatibleWithProtocol(kNativeUiProtocolMajor) ||
        !capabilities.supportsComponent(componentId)) {
      return false;
    }
    if (!_attached) {
      _attached = true;
      _bridge.attachViewClient(_viewId, this);
    }
    _revision += 1;
    final result = await _bridge.createOrUpdateView(
      WireMapper.buildViewConfig(
        viewId: _viewId,
        generation: generation,
        revision: _revision,
        actionId: _actionId,
        enabled: true,
        ackedEventSequence: _lastEventSequence,
        fillWidth: true,
        fillHeight: true,
        semanticLabel: null,
        semanticHint: null,
        testId: null,
        maxConstraintWidth: null,
        maxConstraintHeight: null,
        textDirection: _textDirection,
        localeTag: _localeTag,
        fontScale: _fontScale,
        themeData: _theme,
        props: props,
      ),
    );
    return result.accepted || _disposed;
  }

  /// Takes it off the screen, if it is still there.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (!_attached) return;
    _bridge.detachViewClient(_viewId);
    unawaited(_bridge.disposeView(_viewId));
  }

  @override
  void handleEvent(WireViewEvent event) {
    if (_disposed ||
        event.generation != generation ||
        event.eventSequence <= _lastEventSequence) {
      return;
    }
    _lastEventSequence = event.eventSequence;
    onEvent(event.payload);
  }

  @override
  void handleDiagnostic(NativeDiagnostic diagnostic) {
    debugPrint('native_ui_kit: ${diagnostic.message}');
  }

  @override
  void handleMeasuredSizeChanged({
    required int generation,
    required int revision,
    required double width,
    required double height,
  }) {}
}
