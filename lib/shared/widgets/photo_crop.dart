import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Returns the cropped PNG, the original bytes when offered and selected,
/// or null when the user cancels.
Future<Uint8List?> showPhotoCrop(
  BuildContext context,
  Uint8List bytes, {
  bool allowOriginal = false,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final landscape = descriptor.width >= descriptor.height;
      final longest = math.max(descriptor.width, descriptor.height);
      final target = math.min(longest, 2048);
      final codec = await descriptor.instantiateCodec(
        targetWidth: landscape ? target : null,
        targetHeight: landscape ? null : target,
      );
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          if (!context.mounted) return null;
          final route = MaterialPageRoute<Uint8List>(
            builder: (_) => _PhotoCropPage(
              image: image,
              original: allowOriginal ? bytes : null,
            ),
          );
          final result = await Navigator.of(context).push(route);
          await route.completed;
          return result;
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

class _PhotoCropPage extends StatefulWidget {
  const _PhotoCropPage({required this.image, this.original});

  final ui.Image image;
  final Uint8List? original;

  @override
  State<_PhotoCropPage> createState() => _PhotoCropPageState();
}

class _PhotoCropPageState extends State<_PhotoCropPage> {
  double _zoom = 1;
  late Offset _center = Offset(widget.image.width / 2, widget.image.height / 2);
  late Offset _gestureAnchor;
  late double _gestureZoom;
  bool _exporting = false;
  bool _failed = false;

  double _sideAt(double zoom) =>
      math.min(widget.image.width, widget.image.height) / zoom;

  Rect get _sourceRect => Rect.fromCenter(
    center: _center,
    width: _sideAt(_zoom),
    height: _sideAt(_zoom),
  );

  void _setCrop(Offset center, double zoom) {
    final half = _sideAt(zoom) / 2;
    setState(() {
      _zoom = zoom;
      _center = Offset(
        center.dx.clamp(half, widget.image.width - half),
        center.dy.clamp(half, widget.image.height - half),
      );
    });
  }

  Future<void> _useCrop() async {
    setState(() {
      _exporting = true;
      _failed = false;
    });
    final recorder = ui.PictureRecorder();
    final size = math.max(1, math.min(512, _sourceRect.width.round()));
    Canvas(recorder).drawImageRect(
      widget.image,
      _sourceRect,
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(size, size);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('PNG export failed');
        if (mounted) Navigator.of(context).pop(data.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _exporting = false;
          _failed = true;
        });
      }
    } finally {
      picture.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_exporting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Potong foto')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final side = math.min(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      final center = Offset(side / 2, side / 2);
                      return Center(
                        child: SizedBox.square(
                          dimension: side,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onScaleStart: _exporting
                                ? null
                                : (event) {
                                    _gestureZoom = _zoom;
                                    _gestureAnchor =
                                        _center +
                                        (event.localFocalPoint - center) *
                                            (_sideAt(_zoom) / side);
                                  },
                            onScaleUpdate: _exporting
                                ? null
                                : (event) {
                                    final zoom = (_gestureZoom * event.scale)
                                        .clamp(1.0, 4.0);
                                    _setCrop(
                                      _gestureAnchor -
                                          (event.localFocalPoint - center) *
                                              (_sideAt(zoom) / side),
                                      zoom,
                                    );
                                  },
                            child: CustomPaint(
                              painter: _CropPreview(widget.image, _sourceRect),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const Text('Geser atau perbesar foto'),
              Semantics(
                label: 'Perbesaran foto',
                child: Slider(
                  value: _zoom,
                  min: 1,
                  max: 4,
                  onChanged: _exporting
                      ? null
                      : (zoom) => _setCrop(_center, zoom),
                ),
              ),
              if (_failed) const Text('Foto gagal dipotong. Coba lagi.'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    if (widget.original != null)
                      TextButton(
                        onPressed: _exporting
                            ? null
                            : () => Navigator.of(context).pop(widget.original),
                        child: const Text('Pakai foto asli'),
                      ),
                    FilledButton(
                      onPressed: _exporting ? null : _useCrop,
                      child: Text(
                        _exporting ? 'Memproses…' : 'Pakai hasil crop',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropPreview extends CustomPainter {
  const _CropPreview(this.image, this.source);

  final ui.Image image;
  final Rect source;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      source,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_CropPreview oldDelegate) =>
      oldDelegate.image != image || oldDelegate.source != source;
}
