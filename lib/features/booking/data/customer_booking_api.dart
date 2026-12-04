import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/storage/token_storage.dart';
import '../domain/models/review_photo_model.dart';

class BookingSlotInfo {
  const BookingSlotInfo({
    required this.time,
    required this.available,
    this.reason,
  });

  final String time;
  final bool available;
  final String? reason;
}

class CreatedBooking {
  const CreatedBooking({
    required this.id,
    required this.code,
    required this.status,
    required this.totalAmount,
    this.paymentStatus,
    this.date,
  });

  final String id;
  final String code;
  final String status;
  final int totalAmount;
  final String? paymentStatus;
  final String? date;

  static CreatedBooking fromJson(Map<String, dynamic> json) => CreatedBooking(
    id: '${json['id'] ?? ''}',
    code: json['code'] as String? ?? '',
    status: json['status'] as String? ?? '',
    totalAmount: (json['totalAmount'] as num?)?.toInt() ?? 0,
    paymentStatus: json['paymentStatus'] as String?,
    date: json['date'] as String?,
  );
}

class BookingPayment {
  const BookingPayment({
    required this.booking,
    required this.status,
    required this.checkoutUrl,
    required this.expiresAt,
  });

  final CreatedBooking booking;
  final String status;
  final String? checkoutUrl;
  final DateTime? expiresAt;

  static BookingPayment fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>? ?? const {};
    final payment = json['payment'] as Map<String, dynamic>? ?? const {};
    return BookingPayment(
      booking: CreatedBooking.fromJson(data),
      status: payment['status'] as String? ?? 'pending',
      checkoutUrl: payment['checkoutUrl'] as String?,
      expiresAt: DateTime.tryParse(payment['expiresAt'] as String? ?? '')
          ?.toLocal(),
    );
  }
}

/// Booking availability and creation against the CleanGo backend.
class CustomerBookingApi {
  CustomerBookingApi({ApiClient? client, TokenStorage? tokenStorage})
    : _client = client ?? ApiClient(),
      _tokens = tokenStorage;

  final ApiClient _client;
  final TokenStorage? _tokens;

  Future<String?> _token() async {
    final token = await _tokens?.readAccessToken();
    return token == null || token.isEmpty ? null : token;
  }

  /// Returns the slot board for [date] (`YYYY-MM-DD`). Throws when there is no
  /// customer session so callers can fall back to the local schedule.
  Future<List<BookingSlotInfo>> availability({
    required String date,
    String? serviceId,
  }) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    final query = StringBuffer('?date=$date');
    if (serviceId != null && serviceId.isNotEmpty) {
      query.write('&service=$serviceId');
    }
    final res = await _client.get(
      '${ApiConfig.customerBookings}/availability$query',
      token: token,
    );
    final data = res['data'] as Map<String, dynamic>? ?? const {};
    final slots = data['slots'] as List<dynamic>? ?? const [];
    return slots
        .whereType<Map<String, dynamic>>()
        .map((slot) {
          return BookingSlotInfo(
            time: slot['time'] as String? ?? '',
            available: slot['available'] == true,
            reason: slot['reason'] as String?,
          );
        })
        .toList(growable: false);
  }

  Future<List<CustomerBookingSummary>> fetchBookings() async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    final res = await _client.get(ApiConfig.customerBookings, token: token);
    final list = res['data'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(CustomerBookingSummary.fromJson)
        .toList(growable: false);
  }

  Future<BookingPayment> pay({
    required String bookingId,
    required String method,
  }) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    final res = await _client.post(
      '${ApiConfig.customerBookings}/$bookingId/pay',
      body: {'method': method},
      token: token,
    );
    return BookingPayment.fromJson(res);
  }

  Future<CustomerBookingSummary> fetchBookingSummary(String bookingId) async {
    return CustomerBookingSummary.fromJson(await _fetchOwnedBooking(bookingId));
  }

  Future<({String? paymentStatus, DateTime? deadline})> fetchBookingRefund(
    String bookingId,
  ) async {
    final data = await _fetchOwnedBooking(bookingId);
    return (
      paymentStatus: data['paymentStatus'] as String?,
      deadline: DateTime.tryParse(data['refundDeadlineAt'] as String? ?? ''),
    );
  }

  Future<Map<String, dynamic>> _fetchOwnedBooking(String bookingId) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    final res = await _client.get(
      '${ApiConfig.customerBookings}/$bookingId',
      token: token,
    );
    final data = res['data'] as Map<String, dynamic>? ?? const {};
    if ('${data['id']}' != bookingId) {
      throw StateError('Respons tidak cocok dengan booking.');
    }
    return data;
  }

  Future<CreatedBooking> fetchBooking(String bookingId) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    final res = await _client.get(
      '${ApiConfig.customerBookings}/$bookingId',
      token: token,
    );
    final data = res['data'] as Map<String, dynamic>? ?? const {};
    return CreatedBooking.fromJson(data);
  }

  Future<void> createReview({
    required String bookingId,
    required int rating,
    String? comment,
  }) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    await _client.post(
      '${ApiConfig.customerBookings}/$bookingId/review',
      body: {
        'rating': rating,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
      },
      token: token,
    );
  }

  Future<void> updateReview({
    required String bookingId,
    required int rating,
    String? comment,
  }) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    await _client.patch(
      '${ApiConfig.customerBookings}/$bookingId/review',
      body: {
        'rating': rating,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
      },
      token: token,
    );
  }

  Future<CustomerReview?> fetchReview(String bookingId) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    final res = await _client.get(
      '${ApiConfig.customerBookings}/$bookingId/review',
      token: token,
    );
    final data = res['data'];
    if (data is! Map<String, dynamic>) return null;
    return CustomerReview.fromJson(data);
  }

  Future<ReviewPhotoModel> uploadReviewPhoto({
    required String bookingId,
    required List<int> bytes,
    required String contentType,
  }) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    final res = await _client.postBytes(
      '${ApiConfig.customerBookings}/$bookingId/review/photos',
      bytes: bytes,
      contentType: contentType,
      token: token,
    );
    final data = res['data'] as Map<String, dynamic>? ?? const {};
    return ReviewPhotoModel(
      id: '${data['id'] ?? ''}',
      url: ApiConfig.mediaUrl(data['url'] as String?),
    );
  }

  Future<void> deleteReviewPhoto({
    required String bookingId,
    required String photoId,
  }) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    await _client.delete(
      '${ApiConfig.customerBookings}/$bookingId/review/photos/$photoId',
      token: token,
    );
  }

  Future<void> cancelBooking(String bookingId) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    await _client.post(
      '${ApiConfig.customerBookings}/$bookingId/cancel',
      token: token,
    );
  }

  Future<void> rescheduleBooking({
    required String bookingId,
    required String date,
    required String time,
  }) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    await _client.post(
      '${ApiConfig.customerBookings}/$bookingId/reschedule',
      body: {'date': date, 'time': time},
      token: token,
    );
  }

  Future<CreatedBooking> create({
    required String serviceId,
    required String date,
    required String time,
    String? addressId,
    String notes = '',
    String? promoCode,
  }) async {
    final token = await _token();
    if (token == null) throw StateError('Sesi pelanggan belum tersedia.');
    final normalizedPromo = promoCode?.trim().toUpperCase() ?? '';
    final body = <String, dynamic>{
      'serviceId': int.tryParse(serviceId) ?? serviceId,
      'date': date,
      'time': time,
      if (addressId != null && addressId.isNotEmpty)
        'addressId': int.tryParse(addressId) ?? addressId,
      if (notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (normalizedPromo.isNotEmpty) 'promoCode': normalizedPromo,
    };
    final res = await _client.post(
      ApiConfig.customerBookings,
      body: body,
      token: token,
    );
    final data = res['data'] as Map<String, dynamic>? ?? const {};
    return CreatedBooking.fromJson(data);
  }
}

class CustomerReview {
  const CustomerReview({
    required this.id,
    required this.rating,
    required this.comment,
    required this.editable,
    required this.photos,
  });

  final String id;
  final int rating;
  final String comment;
  final bool editable;
  final List<ReviewPhotoModel> photos;

  static CustomerReview fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'] as List<dynamic>? ?? const [];
    return CustomerReview(
      id: '${json['id'] ?? ''}',
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      comment: json['comment'] as String? ?? '',
      editable: json['editable'] == true,
      photos: rawPhotos
          .whereType<Map<String, dynamic>>()
          .map(
            (photo) => ReviewPhotoModel(
              id: '${photo['id'] ?? ''}',
              url: ApiConfig.mediaUrl(photo['url'] as String?),
            ),
          )
          .toList(growable: false),
    );
  }
}

/// One booking as listed by `GET /api/customer/bookings`.
class CustomerBookingSummary {
  const CustomerBookingSummary({
    required this.id,
    required this.code,
    required this.date,
    required this.time,
    required this.service,
    this.serviceImage,
    required this.servicePrice,
    required this.platformFee,
    required this.discountAmount,
    required this.totalAmount,
    required this.status,
    required this.notes,
    required this.address,
    this.holdUntil,
    this.canCancel = false,
    this.canReschedule = false,
    this.addressLabel = '',
    this.recipientName = '',
    this.recipientPhone = '',
    this.landmark = '',
    this.cleanerName = '',
    this.cleanerPhone = '',
    this.cleanerPhotoUrl = '',
    this.cleanerCompletedBookings,
    this.paymentStatus,
    this.refundDeadlineAt,
    this.reviewDeadlineAt,
    this.paymentMethod = '',
    this.checkoutUrl,
    this.hasReview = false,
    this.reviewEditable = false,
    this.reviewRating,
    this.reviewComment,
    this.reviewPhotos = const [],
    this.latitude,
    this.longitude,
    this.serviceDurationMinutes,
    this.startedAt,
  });

  final String id;
  final String code;
  final String date;
  final String time;
  final String service;
  final String? serviceImage;
  final int servicePrice;
  final int platformFee;
  final int discountAmount;
  final int totalAmount;
  final String status;
  final String notes;
  final String address;
  final DateTime? holdUntil;
  final bool canCancel;
  final bool canReschedule;
  final String addressLabel;
  final String recipientName;
  final String recipientPhone;
  final String landmark;
  final String cleanerName;
  final String cleanerPhone;
  final String cleanerPhotoUrl;
  final int? cleanerCompletedBookings;
  final String? paymentStatus;
  final String paymentMethod;
  final DateTime? refundDeadlineAt;
  final DateTime? reviewDeadlineAt;
  final String? checkoutUrl;
  final bool hasReview;
  final bool reviewEditable;
  final int? reviewRating;
  final String? reviewComment;
  final List<ReviewPhotoModel> reviewPhotos;
  final double? latitude;
  final double? longitude;
  final int? serviceDurationMinutes;
  final DateTime? startedAt;

  DateTime? get scheduledAt {
    final parsed = DateTime.tryParse('${date}T$time:00');
    return parsed;
  }

  bool get isFinished => status == 'Selesai' || status == 'Batal';

  static CustomerBookingSummary fromJson(Map<String, dynamic> json) {
    return CustomerBookingSummary(
      id: '${json['id'] ?? ''}',
      code: json['code'] as String? ?? '',
      date: json['date'] as String? ?? '',
      time: json['time'] as String? ?? '',
      service: json['service'] as String? ?? 'Layanan',
      serviceImage: json['serviceImage'] as String?,
      servicePrice: (json['servicePrice'] as num?)?.toInt() ?? 0,
      platformFee: (json['platformFee'] as num?)?.toInt() ?? 0,
      discountAmount: (json['discountAmount'] as num?)?.toInt() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toInt() ?? 0,
      // Detail endpoint uses DB statuses; list endpoint already uses labels.
      status: switch (json['status']) {
        'awaiting_payment' => 'Menunggu Pembayaran',
        'confirmed' => 'Menunggu Assign',
        'assigned' => 'Menunggu Lokasi',
        'departed' || 'en_route' => 'Menuju Lokasi',
        'in_progress' => 'Sedang Dikerjakan',
        'completed' => 'Selesai',
        'cancelled' => 'Batal',
        'rescheduled' => 'Dijadwalkan Ulang',
        _ => json['status'] as String? ?? 'Menunggu Assign',
      },
      notes: json['notes'] as String? ?? '',
      address: json['address'] as String? ?? '',
      holdUntil: DateTime.tryParse(json['holdUntil'] as String? ?? '')
          ?.toLocal(),
      canCancel: json['canCancel'] == true,
      canReschedule: json['canReschedule'] == true,
      addressLabel: json['addressLabel'] as String? ?? '',
      recipientName: json['recipientName'] as String? ?? '',
      recipientPhone: json['recipientPhone'] as String? ?? '',
      landmark: json['landmark'] as String? ?? '',
      cleanerName: json['cleanerName'] as String? ?? '',
      cleanerPhone: json['cleanerPhone'] as String? ?? '',
      cleanerPhotoUrl: json['cleanerPhotoUrl'] as String? ?? '',
      cleanerCompletedBookings: (json['cleanerCompletedBookings'] as num?)
          ?.toInt(),
      paymentStatus: json['paymentStatus'] as String?,
      paymentMethod: json['paymentMethod'] as String? ?? '',
      refundDeadlineAt: DateTime.tryParse(
        json['refundDeadlineAt'] as String? ?? '',
      ),
      reviewDeadlineAt: DateTime.tryParse(
        json['reviewDeadlineAt'] as String? ?? '',
      ),
      checkoutUrl: json['checkoutUrl'] as String?,
      hasReview: json['hasReview'] == true,
      reviewEditable: json['reviewEditable'] == true,
      reviewRating: (json['reviewRating'] as num?)?.toInt(),
      reviewComment: json['reviewComment'] as String?,
      reviewPhotos: (json['reviewPhotos'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (photo) => ReviewPhotoModel(
              id: '${photo['id'] ?? ''}',
              url: ApiConfig.mediaUrl(photo['url'] as String?),
            ),
          )
          .toList(growable: false),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      serviceDurationMinutes: (json['serviceDurationMinutes'] as num?)?.toInt(),
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? '')
          ?.toLocal(),
    );
  }
}
