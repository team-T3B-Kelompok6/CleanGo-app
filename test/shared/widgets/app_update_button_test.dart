import 'package:cleango_app/shared/widgets/app_update_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('com.cleango.app/update');

  testWidgets('prompts before passing the selected update to Android', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return call.method == 'check'
          ? {'available': true, 'version': 2004, 'size': 30000000}
          : null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AppUpdateButton())),
    );
    await tester.tap(find.text('Cek pembaruan aplikasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(calls.map((call) => call.method), ['check']);
    await tester.tap(find.text('Perbarui'));
    await tester.pumpAndSettle();
    expect(calls.map((call) => call.method), ['check', 'install']);
    expect(calls.last.arguments, {'version': 2004});
  });
}
