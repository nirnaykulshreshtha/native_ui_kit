# ADR 0005: Menus, dialogs, and system sheets have no platform view

- **Status:** Accepted
- **Date:** 2026-12-27

## Context

Menus and dialogs ran inside a transparent Flutter route with a platform view over the whole screen. That view went away only after the system had finished its closing animation, so the page ignored the first touches after a menu closed.

`showNativeBottomSheet` draws a native surface in a Flutter route. It has no system drag behavior, and its content looks like whatever the app draws. A real system sheet is another native window or view controller. Flutter on iOS and Android renders into one view per engine, so a system sheet cannot hold Flutter widgets.

## Decision

1. Menus, dialogs, and action sheets are presented by the app's view controller on iOS, and composed in an activity-level view that draws nothing and takes no touches on Android. No Flutter route and no platform view stand behind them.
2. `showNativeSheet` presents `UISheetPresentationController` and `ModalBottomSheet`. Dart describes the content as typed rows, fields, and segments, and native draws it.
3. `showNativeBottomSheet` stays for content that has to be Flutter widgets.
4. The existing create, update, and dispose calls carry these. The protocol gains messages and becomes 2.1.

## Consequences

- The page takes touches again as soon as the system lets them through.
- System sheets hold only the content kinds the protocol knows. A new kind needs both renderers.
- Flutter's back handling does not see an open menu or sheet. The system closes them.
