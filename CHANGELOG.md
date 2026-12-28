# Changelog

## Unreleased

- Fixed Android icon buttons ignoring every press.
- Fixed Android icon buttons drawing black icons in dark themes, which made them look disabled.
- Added `gestureRecognizers` to `NativeIconButton`.

## 0.1.2

- iOS buttons, icon buttons, menus and text fields use the system's Liquid Glass by default on iOS 26 and later.
- Added media icon tokens: skip previous and next, ten second skips, speed, full screen and its exit, fill and fit, and picture in picture.

## 0.1.1

- Added `showNativeSheet`: the system's own sheet with native rows, choices, switches, fields, segments, row menus, progress, and steps.
- Added `showNativeMenu`, which opens a menu at a point without a widget for each control.
- Fixed the page ignoring the first touch after a menu or dialog closed. They no longer open over a full-screen platform view.
- Fixed native tab bars ignoring taps on iOS 26 and later.
- Action sheet rows on Android line up with the title.
- Added `icon` to `NativeDialogAction`, and the download, pause, stop, music, and video icons.

## 0.1.0

- Fixed lists on iOS jumping and flickering while they scroll under the status bar or home indicator.
- Android lists use Material 3 segmented list items, without disclosure chevrons; checkmark rows show radio buttons.
- Android shows the dropdown menu for the wheel picker style, orders dialog buttons the Material way, and uses Material sheet handle and motion.
- Large app bars on Android now collapse with the finger.
- Lists inside bottom sheets drag the sheet down from their top, and tapping the iOS status bar scrolls to the top.
- Fixed native views falling back to placeholders when the window had no size at launch.
- Fixed the Android back gesture popping pages in hidden tabs or under a sheet.
- Added icon, toggle, split, and floating action buttons, button groups, menus, and links.
- Added text fields, search bar, and text editor.
- Added switch, checkbox, radio group, segmented control, pickers, sliders, stepper, date and time pickers, and chips.
- Added loading and progress indicators, badges, banners, snackbars, and tooltips.
- Added rich text, images, carousel, and symbol effects.
- Added dialogs, action sheets, bottom sheets, popovers, and context menus.
- Added `NativePageRoute` with the platform's transition and back gesture. App bars add a back button by themselves.
- Added `NativeColors`, `NativeTypography`, `NativeShapes`, and `NativeMotion`.
- Large app bars collapse and floating toolbars move away while the body scrolls.
- Fixed a crash on Android when the first native view appeared.
- Snackbars stay above the bottom bar of a `NativeScaffold`.
- Native text on iOS now matches Flutter's text scale, and lists, banners, button groups, text fields, and alerts fit very large text.
- The Android manifest now declares right-to-left support.
