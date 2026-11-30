import 'package:flutter/material.dart';

import 'remote_or_asset_image.dart';

class PhotoPreview extends StatelessWidget {
  const PhotoPreview({
    super.key,
    required this.source,
    required this.label,
    required this.child,
  });

  final String? source;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final photo = source?.trim() ?? '';
    if (photo.isEmpty) return child;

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
                          child: RemoteOrAssetImage(
                            source: photo,
                            fit: BoxFit.contain,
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
