import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_ui_kit/native_ui_kit.dart';
import 'package:native_ui_kit/src/bridge/messages.g.dart';
import 'package:native_ui_kit/testing.dart';

void main() {
  late FakeNativeBridge bridge;
  late BuildContext context;
  setUp(() => bridge = FakeNativeBridge());

  Future<void> pump(WidgetTester tester, {bool native = true}) {
    final app = WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          NativePageRoute<T>(settings: settings, builder: builder),
      home: Builder(
        builder: (inner) {
          context = inner;
          return const SizedBox.expand();
        },
      ),
    );
    return tester.pumpWidget(
      native ? NativeBridgeScope(bridge: bridge, child: app) : app,
    );
  }

  FakeRecordedView sheet() =>
      bridge.allViews.lastWhere((v) => v.config.props is WireSheetProps);
  WireSheetProps props() => sheet().config.props as WireSheetProps;
  void send(WireSheetEvent event) =>
      bridge.simulateEvent(sheet().config.viewId, event);
  int barriers() => find.byType(ModalBarrier).evaluate().length;

  testWidgets('a menu puts nothing over the page', (tester) async {
    await pump(tester);
    final before = barriers();
    final chosen = <String>[];
    final open = showNativeMenu(
      context: context,
      position: const Offset(10, 10),
      items: [
        NativeMenuItem(title: 'Play', onSelected: () => chosen.add('Play')),
      ],
    );
    await tester.pump();
    expect(barriers(), before);
    expect(Navigator.of(context).canPop(), isFalse);

    final menu = bridge.allViews.last;
    bridge.simulateEvent(menu.config.viewId, WireItemPressedEvent(index: 0));
    await tester.pump();
    await open;
    expect(chosen, ['Play']);
    expect(bridge.activeViewIds, isEmpty);
  });

  testWidgets('rows, choices, menus and fields reach their callbacks', (
    tester,
  ) async {
    await pump(tester);
    final log = <String>[];
    var checked = false;
    final open = showNativeSheet<String>(
      context: context,
      builder: (sheet) => NativeSheetContent(
        title: 'Options',
        sections: [
          NativeSheetSection(
            items: [
              NativeSheetRow(
                id: 'choice',
                title: 'Choice',
                accessory: NativeSheetAccessory.checkmark,
                value: checked,
                onTap: () {
                  checked = true;
                  sheet.update();
                },
              ),
              NativeSheetRow(
                id: 'switch',
                title: 'Switch',
                accessory: NativeSheetAccessory.toggle,
                onChanged: (value) => log.add('switch $value'),
              ),
              NativeSheetRow(
                id: 'more',
                title: 'More',
                menu: [
                  NativeMenuItem(
                    title: 'Pause',
                    onSelected: () => log.add('pause'),
                  ),
                ],
              ),
              NativeSheetField(
                id: 'name',
                label: 'Name',
                onChanged: (text) => log.add('typed $text'),
              ),
              NativeSheetSegments(
                id: 'speed',
                label: 'Speed',
                options: const ['1×', '2×'],
                selectedIndex: 0,
                onSelected: (index) => log.add('segment $index'),
              ),
            ],
          ),
        ],
        button: NativeSheetButton(
          label: 'Done',
          onPressed: () => sheet.close('done'),
        ),
      ),
    );
    await tester.pump();

    send(WireSheetEvent(action: WireSheetAction.pressed, itemId: 'choice'));
    await tester.pump();
    expect(props().sections.single.items.first.value, isTrue);

    send(
      WireSheetEvent(
        action: WireSheetAction.toggled,
        itemId: 'switch',
        value: true,
      ),
    );
    send(
      WireSheetEvent(action: WireSheetAction.menu, itemId: 'more', index: 0),
    );
    send(
      WireSheetEvent(
        action: WireSheetAction.textChanged,
        itemId: 'name',
        text: 'Ada',
      ),
    );
    send(
      WireSheetEvent(
        action: WireSheetAction.selected,
        itemId: 'speed',
        index: 1,
      ),
    );
    // A line that is gone by the time its event arrives does nothing.
    send(WireSheetEvent(action: WireSheetAction.pressed, itemId: 'gone'));
    expect(log, ['switch true', 'pause', 'typed Ada', 'segment 1']);

    send(WireSheetEvent(action: WireSheetAction.button));
    await tester.pump();
    expect(await open, 'done');
    expect(bridge.activeViewIds, isEmpty);
  });

  testWidgets('back goes to the last step and closing returns null', (
    tester,
  ) async {
    await pump(tester);
    var step = 1;
    final open = showNativeSheet<String>(
      context: context,
      builder: (sheet) => NativeSheetContent(
        title: 'Step $step',
        page: step,
        sections: const [],
        onBack: step == 0
            ? null
            : () {
                step = 0;
                sheet.update();
              },
      ),
    );
    await tester.pump();
    expect(props().showsBack, isTrue);
    send(WireSheetEvent(action: WireSheetAction.back));
    await tester.pump();
    expect(props().title, 'Step 0');
    expect(props().showsBack, isFalse);
    send(WireSheetEvent(action: WireSheetAction.dismissed));
    await tester.pump();
    expect(await open, isNull);
  });

  testWidgets('a listenable refreshes the open sheet', (tester) async {
    await pump(tester);
    final count = ValueNotifier(1);
    addTearDown(count.dispose);
    final open = showNativeSheet<void>(
      context: context,
      refresh: count,
      builder: (_) =>
          NativeSheetContent(title: '${count.value}', sections: const []),
    );
    await tester.pump();
    count.value = 2;
    await tester.pump();
    expect(props().title, '2');
    send(WireSheetEvent(action: WireSheetAction.dismissed));
    await open;
    count.value = 3;
    await tester.pump();
    expect(bridge.activeViewIds, isEmpty);
  });

  testWidgets('without a native backend the content is drawn by Flutter', (
    tester,
  ) async {
    await pump(tester, native: false);
    final open = showNativeSheet<String>(
      context: context,
      builder: (sheet) => NativeSheetContent(
        title: 'Pick',
        sections: [
          NativeSheetSection(
            items: [
              NativeSheetRow(title: 'First', onTap: () => sheet.close('1')),
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    expect(await open, '1');
    expect(find.text('Pick'), findsNothing);
  });
}
