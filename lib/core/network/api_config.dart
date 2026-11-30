import 'dart:io';

class ApiConfig {
  static String get baseUrl {
    const configured = String.fromEnvironment('API_URL');
    if (configured.trim().isNotEmpty) {
      // Paths already include /api; keep existing phone launch commands compatible.
      return normalizeBaseUrl(configured);
    }
    if (Platform.isAndroid) {
      // 127.0.0.1 berjalan di HP fisik lewat `adb reverse tcp:3101 tcp:3101`.
      // 10.0.2.2 hanya untuk emulator Android.
      return 'http://127.0.0.1:3101';
    }
    return 'http://127.0.0.1:3101';
  }

  static String normalizeBaseUrl(String url) => url
      .trim()
      .replaceFirst(RegExp(r'/+$'), '')
      .replaceFirst(RegExp(r'/api$'), '');

  static String? mediaUrl(String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) return null;
    if (value.startsWith('assets/')) return value;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('/uploads/')) {
      return Uri.parse(baseUrl).resolve(value).toString();
    }
    if (value.startsWith('/')) return '$baseUrl$value';
    return null;
  }

  // Only versioned public catalog files are eligible for disk caching.
  static bool isVersionedCatalogMedia(Uri? uri) {
    if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
      return false;
    }
    final api = Uri.parse(baseUrl);
    return uri.host == api.host &&
        uri.port == api.port &&
        RegExp(r'^/uploads/catalog-optimized/[a-f0-9-]+[.](webp|jpg|png)$')
            .hasMatch(uri.path);
  }

  static const String apiPrefix = '/api';
  static String get customerAuth => '$apiPrefix/customer/auth';
  static String get customerProfile => '$apiPrefix/customer/profile';
  static String get customerAddresses => '$apiPrefix/customer/addresses';
  static String get customerFaqs => '$apiPrefix/customer/faqs';
  static String get customerServices => '$apiPrefix/customer/services';
  static String customerServiceReviews(String serviceId) =>
      '$customerServices/$serviceId/reviews';
  static String get customerBookings => '$apiPrefix/customer/bookings';
  static String get customerChat => '$apiPrefix/customer/chat';
  static String get trackingEtaPreview => '$apiPrefix/tracking/eta-preview';
  static String get customerBanners => '$apiPrefix/customer/banners';
  static String get customerPromos => '$apiPrefix/customer/promos';
  static String get customerPromoValidate =>
      '$apiPrefix/customer/promos/validate';
  static String get customerNotifications =>
      '$apiPrefix/customer/notifications';
  static String get customerPopularCategories =>
      '$apiPrefix/customer/categories/popular';
}
