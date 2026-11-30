import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gizlet_live/src/app.dart';
import 'package:gizlet_live/src/presets.dart';
import 'package:gizlet_live/src/ui/keyboard.dart';

import 'memory_storage.dart';

Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> type(WidgetTester tester, String text) async {
  for (final char in text.split('')) {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA, character: char);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
  }
  await tester.pump();
}

void main() {
  testWidgets('browses with the D-pad and adds a channel', (tester) async {
    final storage = MemoryStorage();
    await tester.pumpWidget(GizletLiveApp(storage: storage));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Gizlet Live'), findsOneWidget);
    expect(find.text(presetChannels.first.name), findsWidgets);

    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(find.text('RTHK Radio 1'), findsWidgets);

    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.byType(OnScreenKeyboard), findsOneWidget);
    await type(tester, 'https://example.com/live.m3u8');
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(OnScreenKeyboard), findsNothing);
    expect(find.text('https://example.com/live.m3u8'), findsOneWidget);

    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 300));

    expect(storage.values['library'], contains('example.com/live.m3u8'));
    expect(find.text('example.com'), findsWidgets);
    await tester.pump(const Duration(seconds: 3));
  });
}
