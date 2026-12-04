import 'package:cleango_app/features/booking/domain/models/review_photo_model.dart';
import 'package:cleango_app/features/order/domain/models/order_model.dart';
import 'package:cleango_app/features/order/pages/history_order_detail_page.dart';
import 'package:cleango_app/features/profile/controllers/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const refundLabel = 'Ajukan refund lewat WhatsApp CS';
const asset = 'assets/icons/service_rumah.png';

OrderHistoryModel booking({
  required String status,
  required String payment,
  DateTime? deadline,
  OrderReviewModel? review,
}) => OrderHistoryModel(
  orderId: '#CG-TEST',
  serviceName: 'Bersih rumah',
  serviceAssetPath: asset,
  schedule: 'Jadwal layanan',
  status: status,
  customerName: 'Pelanggan uji',
  price: 'Rp100.000',
  canReview: false,
  backendBookingId: '1',
  paymentMethod: payment == 'pending' ? 'Tunai' : 'QRIS',
  paymentStatus: payment,
  refundDeadlineAt: deadline,
  rating: review?.rating.toDouble(),
  review: review,
);

Future<void> open(
  WidgetTester tester,
  OrderHistoryModel order, {
  Future<OrderHistoryModel?> Function()? refreshOrder,
}) async {
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => ProfileController(),
      child: MaterialApp(
        home: HistoryOrderDetailPage(
          order: order,
          onReorder: () {},
          refreshOrder: refreshOrder,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('only a paid cancelled booking qualifies before the deadline', () {
    final deadline = DateTime.utc(2030, 1, 3);
    final before = deadline.subtract(const Duration(microseconds: 1));
    final order = booking(status: 'Batal', payment: 'paid', deadline: deadline);
    expect(order.canRequestRefundAt(before), isTrue);
    expect(order.canRequestRefundAt(deadline), isFalse);
    for (final payment in ['pending', 'expired', 'refunded']) {
      expect(
        booking(
          status: 'Batal',
          payment: payment,
          deadline: deadline,
        ).canRequestRefundAt(before),
        isFalse,
      );
    }
    for (final status in ['Selesai', 'Menunggu Assign']) {
      expect(
        booking(
          status: status,
          payment: 'paid',
          deadline: deadline,
        ).canRequestRefundAt(before),
        isFalse,
      );
    }
  });

  testWidgets(
    'detail uses verified payment when a cancelled list item was pending',
    (tester) async {
      final pending = booking(status: 'Batal', payment: 'pending');
      final verified = booking(
        status: 'Batal',
        payment: 'paid',
        deadline: DateTime.now().add(const Duration(hours: 24)),
      );
      await open(tester, pending, refreshOrder: () async => verified);
      expect(find.text(refundLabel), findsOneWidget);
      expect(find.textContaining('Ajukan dalam 48 jam'), findsOneWidget);
    },
  );

  testWidgets(
    'expired refund deadline shows a warning without a refund button',
    (tester) async {
      await open(
        tester,
        booking(
          status: 'Batal',
          payment: 'paid',
          deadline: DateTime.now().subtract(const Duration(hours: 1)),
        ),
      );
      expect(find.text(refundLabel), findsNothing);
      expect(find.textContaining('48 jam sudah berakhir'), findsOneWidget);
    },
  );

  testWidgets('review thumbnail opens a zoomable photo', (tester) async {
    await open(
      tester,
      booking(
        status: 'Selesai',
        payment: 'paid',
        review: OrderReviewModel(
          orderId: '#CG-TEST',
          rating: 5,
          satisfactionTags: const [],
          comment: 'Bersih',
          photos: const [ReviewPhotoModel(id: 'fixture', url: asset)],
          createdAt: DateTime.utc(2030),
        ),
      ),
    );
    final photo = find.bySemanticsLabel('Perbesar foto ulasan');
    await tester.ensureVisible(photo);
    await tester.tap(photo);
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup pratinjau'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });
}
