import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../shared/widgets/remote_or_asset_image.dart';
import '../data/service_icon_catalog.dart';

class ServiceIcon extends StatelessWidget {
  const ServiceIcon({
    required this.path,
    this.size,
    this.color = const Color(0xFF00685F),
    this.fallbackPath = ServiceIconCatalog.fallback,
    super.key,
  });

  final String path;
  final double? size;
  final Color color;
  final String fallbackPath;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(path);
    if (uri?.scheme == 'https' ||
        uri?.scheme == 'http' ||
        path.startsWith('/')) {
      return RemoteOrAssetImage(
        source: path,
        width: size,
        height: size,
        fit: BoxFit.contain,
        fallback: ServiceIcon(path: fallbackPath, size: size, color: color),
      );
    }
    if (path.toLowerCase().endsWith('.svg')) {
      return SvgPicture.asset(
        path,
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
    }
    return Image.asset(
      path,
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.high,
    );
  }
}
