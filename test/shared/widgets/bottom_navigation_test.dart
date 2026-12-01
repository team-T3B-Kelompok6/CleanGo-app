import 'package:cleango_app/shared/widgets/bottom_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tab labels stay fixed while one indicator slides', (
    tester,
  ) async {
    var current = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Text('Konten $current'),
            bottomNavigationBar: BottomNavigation(
              currentIndex: current,
              onDestinationSelected: (index) => setState(() => current = index),
            ),
          ),
        ),
      ),
    );
    final footer = find.byType(BottomNavigation);
    final dot = find.byKey(const ValueKey('active-tab-indicator'));
    final originalFooter = tester.getRect(footer);
    final originalX = tester.getCenter(dot).dx;
    final servicesLabel = find.text('Layanan');
    final servicesX = tester.getCenter(servicesLabel).dx;

    await tester.tap(servicesLabel);
    await tester.pump();
    expect(find.text('Konten 1'), findsOneWidget);
    expect(tester.getCenter(dot).dx, originalX);
    await tester.pump(const Duration(milliseconds: 130));
    expect(tester.getRect(footer), originalFooter);
    expect(tester.getCenter(dot).dx, greaterThan(originalX));
    expect(tester.getCenter(dot).dx, lessThan(servicesX));
    await tester.pumpAndSettle();
    expect(tester.getRect(footer), originalFooter);
    expect(tester.getCenter(dot).dx, closeTo(servicesX, 1));
  });
}
