import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/patient/specialty_filter_chips.dart';

void main() {
  testWidgets('each specialty filter chip changes the selected filter', (tester) async {
    var selected = 'all';
    await tester.view.setPhysicalSize(const Size(900, 900));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(
        builder: (context, setState) => Scaffold(
          body: SpecialtyFilterChips(
            selected: selected,
            onSelected: (value) => setState(() => selected = value),
          ),
        ),
      ),
    ));

    for (final entry in SpecialtyFilterChips.filters) {
      final label = entry.$1;
      final value = entry.$2;
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(selected, value);
      final chip = tester.widget<ChoiceChip>(
        find.ancestor(of: find.text(label), matching: find.byType(ChoiceChip)),
      );
      expect(chip.selected, isTrue);
    }
  });
}
