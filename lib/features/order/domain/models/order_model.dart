import '../../../booking/domain/models/review_photo_model.dart';

enum OrderStatusStage {
  dikonfirmasi,
  ditugaskan,
  dalamPerjalanan,
  sedangDikerjakan,
  selesai,
}

class RoutePoint {
  const RoutePoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  static bool isValid(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    if (lat.isNaN || lng.isNaN) return false;
    if (lat < -90.0 || lat > 90.0) return false;
    if (lng < -180.0 || lng > 180.0) return false;
    return true;
  }
}

extension OrderStatusStageExtension on OrderStatusStage {
  int get stepNumber => index + 1;

  double get progress => switch (this) {
    OrderStatusStage.dikonfirmasi => 0.2,
    OrderStatusStage.ditugaskan => 0.4,
    OrderStatusStage.dalamPerjalanan => 0.66,
    OrderStatusStage.sedangDikerjakan => 0.85,
    OrderStatusStage.selesai => 1.0,
  };

  String get statusLabel => switch (this) {
    OrderStatusStage.dikonfirmasi => 'PESANAN DIKONFIRMASI',
    OrderStatusStage.ditugaskan => 'CLEANER DITUGASKAN',
    OrderStatusStage.dalamPerjalanan => 'CLEANER MENUJU LOKASI',
    OrderStatusStage.sedangDikerjakan => 'SEDANG DIKERJAKAN',
    OrderStatusStage.selesai => 'PESANAN SELESAI',
  };

  String get travelDescription => switch (this) {
    OrderStatusStage.dikonfirmasi =>
      'Pesanan diterima & diverifikasi sistem CleanGo.',
    OrderStatusStage.ditugaskan =>
      'Cleaner telah ditugaskan dan bersiap berangkat.',
    OrderStatusStage.dalamPerjalanan =>
      'Posisi cleaner diperbarui selama perjalanan.',
    OrderStatusStage.sedangDikerjakan => 'Layanan sedang berlangsung.',
    OrderStatusStage.selesai =>
      'Pembersihan telah selesai dikerjakan dengan hasil optimal.',
  };

  String get title {
    switch (this) {
      case OrderStatusStage.dikonfirmasi:
        return 'Dikonfirmasi';
      case OrderStatusStage.ditugaskan:
        return 'Ditugaskan & Berangkat';
      case OrderStatusStage.dalamPerjalanan:
        return 'Dalam Perjalanan';
      case OrderStatusStage.sedangDikerjakan:
        return 'Sedang Dikerjakan';
      case OrderStatusStage.selesai:
        return 'Selesai';
    }
  }

  String get description {
    switch (this) {
      case OrderStatusStage.dikonfirmasi:
        return 'Pesanan diterima & diverifikasi sistem CleanGo.';
      case OrderStatusStage.ditugaskan:
        return 'Cleaner ditugaskan oleh Admin dan bersiap berangkat.';
      case OrderStatusStage.dalamPerjalanan:
        return 'Cleaner sedang berkendara menuju alamat Anda.';
      case OrderStatusStage.sedangDikerjakan:
        return 'Layanan dimulai setelah verifikasi alamat.';
      case OrderStatusStage.selesai:
        return 'Pengecekan kualitas kerja dan konfirmasi selesai.';
    }
  }
}

class ScheduledOrderModel {
  const ScheduledOrderModel({
    required this.status,
    required this.arrivalEstimate,
    required this.travelDescription,
    required this.progress,
    required this.serviceName,
    required this.serviceImagePath,
    required this.orderNumber,
    required this.price,
    required this.paymentStatus,
    this.paymentState,
    this.stage = OrderStatusStage.dikonfirmasi,
    this.cleanerName = '',
    this.cleanerCompletedBookings,
    this.cleanerCompletedTasks = '',
    this.cleanerAvatarPath = '',
    this.cleanerPhotoUrl = '',
    this.cleanerPhone = '',
    this.destinationAddress = '',
    this.destinationSubAddress = '',
    this.originLocation = '',
    this.distanceKm = 'Menunggu keberangkatan',
    this.estimatedMinutes = 'Belum tersedia',
    this.estimatedArrivalTime = 'Belum tersedia',
    this.cleanerLatitude = -7.95565,
    this.cleanerLongitude = 112.61785,
    this.destinationLatitude = -7.93980,
    this.destinationLongitude = 112.62650,
    this.hasDestinationCoordinates = true,
    this.backendBookingId,
    this.holdUntil,
    this.canCancel = false,
    this.canReschedule = false,
    this.hasCleanerCoordinates = true,
    this.etaSource = 'Lokasi cleaner belum dibagikan',
    this.etaUpdatedAt,
    this.locationUpdatedAt,
    this.routePoints = const [],
    this.scheduledAt,
    this.note = '',
    this.paymentMethod = 'QRIS',
    this.servicePrice = 300000,
    this.platformFee = 5000,
    this.discountAmount = 0,
    this.customerName = '',
    this.customerPhone = '(+62) 81223728077',
    this.serviceDurationMinutes,
    this.workStartedAt,
    this.travelDepartedAt,
    this.travelArrivedAt,
  });

  final String status;
  final String arrivalEstimate;
  final String travelDescription;
  final double progress;
  final String serviceName;
  final String serviceImagePath;
  final String orderNumber;
  final String price;
  final String paymentStatus;
  final String? paymentState;
  final OrderStatusStage stage;
  final String cleanerName;
  final int? cleanerCompletedBookings;
  final String cleanerCompletedTasks;
  final String cleanerAvatarPath;
  final String? cleanerPhotoUrl;
  final String cleanerPhone;
  final String destinationAddress;
  final String destinationSubAddress;
  final String originLocation;
  final String distanceKm;
  final String estimatedMinutes;
  final String estimatedArrivalTime;
  final double cleanerLatitude;
  final double cleanerLongitude;
  final double destinationLatitude;
  final double destinationLongitude;
  final bool hasDestinationCoordinates;
  final String? backendBookingId;
  final DateTime? holdUntil;
  final bool canCancel;
  final bool canReschedule;
  final bool hasCleanerCoordinates;
  final String etaSource;
  final DateTime? etaUpdatedAt;
  final DateTime? locationUpdatedAt;

  bool hasFreshCleanerLocation(DateTime now) {
    if (!hasCleanerCoordinates ||
        !RoutePoint.isValid(cleanerLatitude, cleanerLongitude)) {
      return false;
    }
    if (backendBookingId == null) return true;
    final timestamp = locationUpdatedAt;
    if (timestamp == null) return false;
    final age = now.difference(timestamp);
    return !age.isNegative && age < const Duration(minutes: 5);
  }

  final List<RoutePoint> routePoints;
  final DateTime? scheduledAt;
  final String note;
  final String paymentMethod;
  final int servicePrice;
  final int platformFee;
  final int discountAmount;
  final String customerName;
  final String customerPhone;
  final int? serviceDurationMinutes;
  final DateTime? workStartedAt;

  /// Timestamp berangkat/tiba perjalanan cleaner dari respons tracking.
  /// Null berarti backend belum mencatat fase tersebut.
  final DateTime? travelDepartedAt;
  final DateTime? travelArrivedAt;

  ScheduledOrderModel copyWith({
    String? status,
    String? arrivalEstimate,
    String? travelDescription,
    double? progress,
    String? serviceName,
    String? serviceImagePath,
    String? orderNumber,
    String? price,
    String? paymentStatus,
    String? paymentState,
    OrderStatusStage? stage,
    String? cleanerName,
    int? cleanerCompletedBookings,
    String? cleanerCompletedTasks,
    String? cleanerAvatarPath,
    String? cleanerPhotoUrl,
    String? cleanerPhone,
    String? destinationAddress,
    String? destinationSubAddress,
    String? originLocation,
    String? distanceKm,
    String? estimatedMinutes,
    String? estimatedArrivalTime,
    double? cleanerLatitude,
    double? cleanerLongitude,
    double? destinationLatitude,
    double? destinationLongitude,
    bool? hasDestinationCoordinates,
    String? backendBookingId,
    DateTime? holdUntil,
    bool? canCancel,
    bool? canReschedule,
    bool? hasCleanerCoordinates,
    String? etaSource,
    DateTime? etaUpdatedAt,
    DateTime? locationUpdatedAt,
    bool clearLocationUpdatedAt = false,
    List<RoutePoint>? routePoints,
    bool clearEtaUpdatedAt = false,
    DateTime? scheduledAt,
    String? note,
    String? paymentMethod,
    int? servicePrice,
    int? platformFee,
    int? discountAmount,
    String? customerName,
    String? customerPhone,
    int? serviceDurationMinutes,
    DateTime? workStartedAt,
    DateTime? travelDepartedAt,
    DateTime? travelArrivedAt,
  }) {
    return ScheduledOrderModel(
      serviceDurationMinutes:
          serviceDurationMinutes ?? this.serviceDurationMinutes,
      workStartedAt: workStartedAt ?? this.workStartedAt,
      travelDepartedAt: travelDepartedAt ?? this.travelDepartedAt,
      travelArrivedAt: travelArrivedAt ?? this.travelArrivedAt,
      status: status ?? this.status,
      arrivalEstimate: arrivalEstimate ?? this.arrivalEstimate,
      travelDescription: travelDescription ?? this.travelDescription,
      progress: progress ?? this.progress,
      serviceName: serviceName ?? this.serviceName,
      serviceImagePath: serviceImagePath ?? this.serviceImagePath,
      orderNumber: orderNumber ?? this.orderNumber,
      price: price ?? this.price,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentState: paymentState ?? this.paymentState,
      stage: stage ?? this.stage,
      cleanerName: cleanerName ?? this.cleanerName,
      cleanerCompletedBookings:
          cleanerCompletedBookings ?? this.cleanerCompletedBookings,
      cleanerCompletedTasks:
          cleanerCompletedTasks ?? this.cleanerCompletedTasks,
      cleanerAvatarPath: cleanerAvatarPath ?? this.cleanerAvatarPath,
      cleanerPhotoUrl: cleanerPhotoUrl ?? this.cleanerPhotoUrl,
      cleanerPhone: cleanerPhone ?? this.cleanerPhone,
      destinationAddress: destinationAddress ?? this.destinationAddress,
      destinationSubAddress:
          destinationSubAddress ?? this.destinationSubAddress,
      originLocation: originLocation ?? this.originLocation,
      distanceKm: distanceKm ?? this.distanceKm,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      estimatedArrivalTime: estimatedArrivalTime ?? this.estimatedArrivalTime,
      cleanerLatitude: cleanerLatitude ?? this.cleanerLatitude,
      cleanerLongitude: cleanerLongitude ?? this.cleanerLongitude,
      destinationLatitude: destinationLatitude ?? this.destinationLatitude,
      destinationLongitude: destinationLongitude ?? this.destinationLongitude,
      hasDestinationCoordinates:
          hasDestinationCoordinates ?? this.hasDestinationCoordinates,
      backendBookingId: backendBookingId ?? this.backendBookingId,
      holdUntil: holdUntil ?? this.holdUntil,
      canCancel: canCancel ?? this.canCancel,
      canReschedule: canReschedule ?? this.canReschedule,
      hasCleanerCoordinates:
          hasCleanerCoordinates ?? this.hasCleanerCoordinates,
      etaSource: etaSource ?? this.etaSource,
      locationUpdatedAt: clearLocationUpdatedAt
          ? null
          : locationUpdatedAt ?? this.locationUpdatedAt,
      etaUpdatedAt: clearEtaUpdatedAt
          ? null
          : etaUpdatedAt ?? this.etaUpdatedAt,
      routePoints: routePoints ?? this.routePoints,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      note: note ?? this.note,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      servicePrice: servicePrice ?? this.servicePrice,
      platformFee: platformFee ?? this.platformFee,
      discountAmount: discountAmount ?? this.discountAmount,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
    );
  }
}

class OrderReviewModel {
  const OrderReviewModel({
    required this.orderId,
    required this.rating,
    required this.satisfactionTags,
    required this.comment,
    this.photos = const [],
    required this.createdAt,
  });

  final String orderId;
  final int rating;
  final List<String> satisfactionTags;
  final String comment;
  final List<ReviewPhotoModel> photos;
  final DateTime createdAt;

  List<String> get photoPaths => photos
      .map((photo) => photo.url ?? '')
      .where((url) => url.isNotEmpty)
      .toList(growable: false);
}

class OrderHistoryModel {
  const OrderHistoryModel({
    this.orderId = '#CG-82910',
    required this.serviceName,
    required this.serviceAssetPath,
    required this.schedule,
    required this.status,
    required this.customerName,
    required this.price,
    required this.canReview,
    this.hasReview = false,
    this.backendBookingId,
    this.paymentStatus,
    this.refundDeadlineAt,
    this.reviewDeadlineAt,
    this.rating,
    this.cleanerName = '',
    this.cleanerAvatarPath = '',
    this.review,
    this.address = '',
    this.note = '',
    this.paymentMethod = 'QRIS',
    this.servicePrice = 300000,
    this.platformFee = 5000,
    this.discountAmount = 0,
  });

  final String orderId;
  final String serviceName;
  final String serviceAssetPath;
  final String schedule;
  final String status;
  final String customerName;
  final String price;
  final bool canReview;
  final bool hasReview;
  final String? backendBookingId;
  final double? rating;
  final String? paymentStatus;
  final DateTime? refundDeadlineAt;
  final DateTime? reviewDeadlineAt;
  bool get isCancelled =>
      ['BATAL', 'DIBATALKAN', 'CANCELLED'].contains(status.toUpperCase());
  bool get hasPaidRefundWindow =>
      backendBookingId != null &&
      isCancelled &&
      paymentStatus?.trim().toLowerCase() == 'paid' &&
      refundDeadlineAt != null;

  bool canRequestRefundAt(DateTime now) =>
      hasPaidRefundWindow && now.isBefore(refundDeadlineAt!);
  final String cleanerName;
  final String cleanerAvatarPath;
  final OrderReviewModel? review;
  final String address;
  final String note;
  final String paymentMethod;
  final int servicePrice;
  final int platformFee;
  final int discountAmount;

  OrderHistoryModel copyWith({
    String? orderId,
    String? serviceName,
    String? serviceAssetPath,
    String? schedule,
    String? status,
    String? customerName,
    String? price,
    bool? canReview,
    bool? hasReview,
    String? backendBookingId,
    String? paymentStatus,
    DateTime? refundDeadlineAt,
    DateTime? reviewDeadlineAt,
    bool clearRefundDeadline = false,
    double? rating,
    String? cleanerName,
    String? cleanerAvatarPath,
    OrderReviewModel? review,
    String? address,
    String? note,
    String? paymentMethod,
    int? servicePrice,
    int? platformFee,
    int? discountAmount,
  }) {
    return OrderHistoryModel(
      orderId: orderId ?? this.orderId,
      serviceName: serviceName ?? this.serviceName,
      serviceAssetPath: serviceAssetPath ?? this.serviceAssetPath,
      schedule: schedule ?? this.schedule,
      status: status ?? this.status,
      customerName: customerName ?? this.customerName,
      price: price ?? this.price,
      canReview: canReview ?? this.canReview,
      hasReview: hasReview ?? this.hasReview,
      backendBookingId: backendBookingId ?? this.backendBookingId,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      refundDeadlineAt: clearRefundDeadline
          ? null
          : refundDeadlineAt ?? this.refundDeadlineAt,
      reviewDeadlineAt: reviewDeadlineAt ?? this.reviewDeadlineAt,
      rating: rating ?? this.rating,
      cleanerName: cleanerName ?? this.cleanerName,
      cleanerAvatarPath: cleanerAvatarPath ?? this.cleanerAvatarPath,
      review: review ?? this.review,
      address: address ?? this.address,
      note: note ?? this.note,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      servicePrice: servicePrice ?? this.servicePrice,
      platformFee: platformFee ?? this.platformFee,
      discountAmount: discountAmount ?? this.discountAmount,
    );
  }
}
