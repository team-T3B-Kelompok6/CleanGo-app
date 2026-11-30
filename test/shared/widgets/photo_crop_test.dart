import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cleango_app/shared/widgets/photo_crop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Uint8List original;

  setUp(() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..drawRect(const Rect.fromLTWH(0, 0, 40, 40), Paint()..color = Colors.red)
      ..drawRect(
        const Rect.fromLTWH(40, 0, 40, 40),
        Paint()..color = Colors.blue,
      );
    final picture = recorder.endRecording();
    final image = await picture.toImage(80, 40);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    original = data!.buffer.asUint8List();
    image.dispose();
    picture.dispose();
  });

  Future<void> openCrop(
    WidgetTester tester,
    ValueChanged<Uint8List?> onResult,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => onResult(
                await showPhotoCrop(context, original, allowOriginal: true),
              ),
              child: const Text('Buka foto'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka foto'));
    await tester.runAsync(() async {
      for (
        var attempt = 0;
        attempt < 15 && find.text('Potong foto').evaluate().isEmpty;
        attempt++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pumpAndSettle();
      }
    });
    expect(find.text('Potong foto'), findsOneWidget);
  }

  testWidgets('returns a square PNG after the user drags the photo', (
    tester,
  ) async {
    Uint8List? result;
    await openCrop(tester, (value) => result = value);
    final cropView = find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint &&
          widget.painter.runtimeType.toString() == '_CropPreview',
    );
    await tester.drag(cropView, const Offset(-180, 0));
    await tester.pump();
    await tester.tap(find.text('Pakai hasil crop'));
    await tester.runAsync(() async {
      for (var attempt = 0; attempt < 15 && result == null; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pumpAndSettle();
      }
      final codec = await ui.instantiateImageCodec(result!);
      final image = (await codec.getNextFrame()).image;
      final pixels = (await image.toByteData())!;
      expect(image.width, 40);
      expect(image.height, 40);
      expect(
        pixels.getUint8((20 * 40 + 12) * 4 + 2),
        (Colors.blue.b * 255).round(),
      );
      image.dispose();
      codec.dispose();
    });
  });

  testWidgets('allows review photos to keep the original', (tester) async {
    Uint8List? result;
    await openCrop(tester, (value) => result = value);
    await tester.tap(find.text('Pakai foto asli'));
    await tester.pumpAndSettle();
    expect(identical(result, original), isTrue);
  });
}
