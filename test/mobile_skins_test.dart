import 'package:dice_roller/settings.dart';
import 'package:dice_roller/widgets/die_picker_sheet.dart';
import 'package:dice_roller/widgets/picker_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final compact in [false, true]) {
    testWidgets('mobile skin selection and persistence, compact=$compact', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = compact ? const Size(320, 520) : const Size(412, 880);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final settings = await AppSettings.load();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(compact ? 2 : 1)),
            child: child!,
          ),
          home: const Scaffold(body: Text('Open')),
        ),
      );
      final result = showDiePicker(tester.element(find.text('Open')), settings);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skins'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Ruby'),
        110,
        scrollable: find.descendant(of: find.byType(GridView), matching: find.byType(Scrollable)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ruby'));
      await tester.pumpAndSettle();
      expect(settings.skin.id, 'ruby');
      expect((await AppSettings.load()).skin.id, 'ruby');
      expect(find.text('Skins'), findsOneWidget);
      await tester.tap(find.text('Dice'));
      await tester.pumpAndSettle();
      final tile = tester.widget<PickerTile>(find.byType(PickerTile).first);
      expect((tile.painter as DieIconPainter).skin.id, 'ruby');
      await tester.tap(find.byType(PickerTile).first);
      await tester.pumpAndSettle();
      expect(await result, isNotNull);
    });
  }
}
