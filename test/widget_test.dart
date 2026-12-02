import 'package:addictionapps/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Dashboard renders core feature sections',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const AddictionApp());
    await tester.pumpAndSettle();

    expect(find.text('Addiction Control'), findsOneWidget);

    final listScrollable = find.byType(Scrollable).first;

    await tester.scrollUntilVisible(
      find.text('1. Dynamic URL Blocker'),
      200,
      scrollable: listScrollable,
    );
    expect(find.text('1. Dynamic URL Blocker'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('2. Jadwal Kunci Harian'),
      200,
      scrollable: listScrollable,
    );
    expect(find.text('2. Jadwal Kunci Harian'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('3. Extreme Anti-Smoke'),
      200,
      scrollable: listScrollable,
    );
    expect(find.text('3. Extreme Anti-Smoke'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('4. Extreme Shalat + Lock HP'),
      200,
      scrollable: listScrollable,
    );
    expect(find.text('4. Extreme Shalat + Lock HP'), findsOneWidget);
  });
}
