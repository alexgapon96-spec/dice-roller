import 'package:dice_roller/dice/geometry.dart';
import 'package:dice_roller/feedback/roll_feedback.dart';
import 'package:dice_roller/home_screen.dart';
import 'package:dice_roller/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Silent extends RollFeedback {
  _Silent(super.settings);
  @override
  Future<void> rollStarted() async {}
}

void main() {
  testWidgets('5d6 totals, reroll, limits and mode changes', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'vibration_on': false, 'sound_on': false});
    final settings = await AppSettings.load();
    settings.dieType = DieType.d6;
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(settings: settings, feedback: _Silent(settings)),
      ),
    );
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Advantage');
    await tap('1d6');
    for (final invalid in ['0', '21', '']) {
      await tester.enterText(find.byType(TextField), invalid);
      await tester.pump();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    }
    await tester.enterText(find.byType(TextField), '5');
    await tester.pump();
    await tap('Set');
    expect(find.text('5d6'), findsOneWidget);
    expect(find.text('Advantage'), findsNothing);
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(const Offset(90, 136));
      await tester.pump();
      expect(find.text('Rolling…'), findsOneWidget);
      await tester.pumpAndSettle();
      final expression = tester.widget<Text>(find.textContaining(' + ')).data!;
      final faces = expression.split(' + ').map(int.parse).toList();
      expect(faces, hasLength(5));
      expect(faces, everyElement(inInclusiveRange(1, 6)));
      expect(find.text(' = ${faces.reduce((a, b) => a + b)}'), findsOneWidget);
    }
    await tester.tap(find.byTooltip('Remove die'));
    await tester.pumpAndSettle();
    expect(find.text('4d6'), findsOneWidget);
    expect(find.textContaining(' = '), findsNothing);
    await tap('4d6');
    await tester.enterText(find.byType(TextField), '1');
    await tester.pump();
    await tap('Set');
    expect(find.text('Normal'), findsOneWidget);
    await tap('Disadvantage');
    await tester.tap(find.byTooltip('Add die'));
    await tester.pumpAndSettle();
    expect(find.text('2d6'), findsOneWidget);
    expect(find.text('Disadvantage'), findsNothing);
  });
}
