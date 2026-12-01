import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'remote_or_asset_image.dart';

class PhotoPreview extends StatelessWidget {
  const PhotoPreview({
    super.key,
    required this.source,
    required this.label,
    required this.child,
  }) : _bytes = null;

  const PhotoPreview.memory({
    super.key,
    required Uint8List bytes,
    required this.label,
    required this.child,
  }) : source = null,
       _bytes = bytes;

  final String? source;
  final Uint8List? _bytes;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final photo = source?.trim() ?? '';
    final bytes = _bytes;
    if (photo.isEmpty && (bytes == null || bytes.isEmpty)) return child;

    return Semantics(
      button: true,
      label: 'Perbesar $label',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => Dialog.fullscreen(
            backgroundColor: Colors.black,
            child: SafeArea(
              child: Column(
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: IconButton(
                      tooltip: 'Tutup pratinjau',
                      onPressed: () => Navigator.of(context).pop(),
                      color: Colors.white,
                      icon: const Icon(Icons.close),
                    ),
                  ),
                  Expanded(
                    child: InteractiveViewer(
                      maxScale: 4,
                      child: Semantics(
                        image: true,
                        label: label,
                        child: SizedBox.expand(
                          child: bytes == null
                              ? RemoteOrAssetImage(
                                  source: photo,
                                  fit: BoxFit.contain,
                                )
                              : Image.memory(
                                  bytes,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => const Center(
                                    child: Text(
                                      'Pratinjau foto tidak dapat ditampilkan.',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}
