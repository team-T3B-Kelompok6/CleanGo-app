import 'dart:async';

import 'package:cleango_app/features/booking/data/customer_booking_api.dart';
import 'package:cleango_app/features/address/controllers/address_controller.dart';
import 'package:cleango_app/features/address/domain/models/address_model.dart';
import 'package:cleango_app/features/booking/controllers/booking_controller.dart';
import 'package:cleango_app/features/checkout/controllers/payment_flow_controller.dart';
import 'package:cleango_app/features/checkout/domain/models/payment_method_model.dart';
import 'package:cleango_app/features/order/controllers/order_controller.dart';
import 'package:cleango_app/features/order/domain/models/order_model.dart';

import '../../fixtures/demo_services.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('service-day routing uses the operational Jakarta date', () {
    expect(
      PaymentFlowController.isServiceToday(
        '2030-01-02',
        now: DateTime.utc(2030, 1, 1, 18),
      ),
      isTrue,
    );
    expect(
      PaymentFlowController.isServiceToday(
        '2030-01-03',
        now: DateTime.utc(2030, 1, 1, 18),
      ),
      isFalse,
    );
  });

  test('only exposes QRIS and cash payment methods', () {
    expect(paymentMethods.map((method) => method.type), [
      PaymentMethodType.qris,
      PaymentMethodType.cash,
    ]);
  });

  group('PaymentFlowController', () {
    late BookingController booking;
    late AddressController addresses;
    late OrderController orders;
    late PaymentFlowController controller;
    late _BookingApi api;

    setUp(() async {
      controller = PaymentFlowController();
      api = _BookingApi();
      const uji = AddressModel(
        id: 'uji-1',
        title: 'Rumah Uji',
        fullAddress: 'Jl. Uji No. 1, Kota Uji',
        type: 'Rumah',
        contactName: 'Pemilik Uji',
        phoneNumber: '081200000001',
        isPrimary: true,
        latitude: -7.95,
        longitude: 112.61,
      );
      booking = BookingController(bookingApi: api)
        ..startBooking(DemoServices.demoServices.first);
      booking.selectDate(DateTime(2030, 1, 3));
      await booking.loadAvailability();
      booking.selectTime('10:00');
      booking.updateAddress(uji.toCleaningAddress(), addressId: uji.id);
      addresses = AddressController(initialAddresses: const [uji]);
      orders = OrderController();
    });

    tearDown(() {
      booking.dispose();
      addresses.dispose();
      orders.dispose();
    });

    test('kode promo diteruskan ke server dan mengubah kunci draf', () async {
      await controller.createOrder(
        booking: booking,
        addresses: addresses,
        orders: orders,
        method: paymentMethodByType(PaymentMethodType.cash),
        totalPayment: 'Rp145.000',
        servicePrice: 150000,
        platformFee: 5000,
        discountAmount: 10000,
        promoCode: 'hemat10',
        now: DateTime(2030, 1, 2),
      );
      expect(api.lastPromoCode, 'HEMAT10');

      api.lastPromoCode = null;
      await booking.createBookingOnServer();
      expect(api.createdCount, 2);
      expect(api.lastPromoCode, 'HEMAT10');
    });

    test('cash completion clears draft before identical new booking', () async {
      await controller.createOrder(
        booking: booking,
        addresses: addresses,
        orders: orders,
        method: paymentMethodByType(PaymentMethodType.cash),
        totalPayment: 'Rp155.000',
        servicePrice: 150000,
        platformFee: 5000,
        discountAmount: 0,
        now: DateTime(2030, 1, 2),
      );
      expect(api.createdCount, 1);
      expect(booking.serverBookingId, isNull);
      await orders.cancelScheduledOrder();
      await booking.createBookingOnServer();
      expect(api.createdCount, 2);
    });

    test(
      'server checkout selects the new booking instead of the completed one',
      () async {
        orders.dispose();
        orders = OrderController(bookingApi: api);
        CustomerBookingSummary summary(String id, String status) =>
            CustomerBookingSummary.fromJson({
              'id': id,
              'code': 'CG-$id',
              'date': '2030-01-03',
              'time': '10:00',
              'status': status,
              'paymentMethod': 'cash',
              'paymentStatus': 'pending',
            });
        api.serverOrders = [summary('41', 'completed')];
        await orders.loadFromApi();
        expect(orders.scheduledOrder.backendBookingId, '41');
        api.serverOrders = [
          summary('42', 'confirmed'),
          summary('41', 'completed'),
        ];
        final isSameDay = await controller.createOrder(
          booking: booking,
          addresses: addresses,
          orders: orders,
          method: paymentMethodByType(PaymentMethodType.cash),
          totalPayment: 'Rp155.000',
          servicePrice: 150000,
          platformFee: 5000,
          discountAmount: 0,
          now: DateTime.utc(2030, 1, 2, 18),
        );
        expect(isSameDay, isTrue);
        expect(orders.scheduledOrder.backendBookingId, '42');
        expect(orders.currentStage, OrderStatusStage.dikonfirmasi);
        expect(orders.historyOrders.single.orderId, '#CG-41');
        expect(api.paidCalls, 1);
      },
    );

    test(
      'Back then reopen and timeout retry reuse booking across routes',
      () async {
        api.status = 'pending';
        Future<bool?> submit() => controller.createOrder(
          booking: booking,
          addresses: addresses,
          orders: orders,
          method: paymentMethodByType(PaymentMethodType.qris),
          totalPayment: 'Rp155.000',
          servicePrice: 150000,
          platformFee: 5000,
          discountAmount: 0,
          now: DateTime(2030, 1, 2),
        );
        expect(await submit(), isNull);
        controller = PaymentFlowController();
        api.timeoutPayment = true;
        await expectLater(submit(), throwsA(isA<TimeoutException>()));
        controller = PaymentFlowController();
        api.timeoutPayment = false;
        expect(await submit(), isNull);
        expect(api.createdCount, 1);
        expect(api.paidCalls, 3);
      },
    );

    test('pending payment retry reuses booking and confirms only server-paid order', () async {
      api.status = 'pending';
      orders.completeScheduledOrder();
      final method = paymentMethodByType(PaymentMethodType.qris);
      final first = await controller.createOrder(
        booking: booking,
        addresses: addresses,
        orders: orders,
        method: method,
        totalPayment: 'Rp155.000',
        servicePrice: 150000,
        platformFee: 5000,
        discountAmount: 0,
        now: DateTime(2030, 1, 2),
      );
      expect(first, isNull);
      expect(orders.hasScheduledOrder, isFalse);
      expect(api.createdCount, 1);
      expect(api.paidCalls, 1);
      expect(controller.bookingId, '42');

      api.status = 'paid';
      final paid = await controller.createOrder(
        booking: booking,
        addresses: addresses,
        orders: orders,
        method: method,
        totalPayment: 'Rp155.000',
        servicePrice: 150000,
        platformFee: 5000,
        discountAmount: 0,
        checkStatus: true,
        now: DateTime(2030, 1, 2),
      );
      expect(paid, isFalse);
      expect(api.createdCount, 1);
      expect(api.paidCalls, 1);
      expect(api.fetchCalls, 1);
      expect(orders.hasScheduledOrder, isTrue);
    });

    test(
      'two completed payments preserve both bookings and their own costs',
      () async {
        orders.completeScheduledOrder();
        booking.updateNote('Catatan pesanan pertama');
        await controller.createOrder(
          booking: booking,
          addresses: addresses,
          orders: orders,
          method: paymentMethodByType(PaymentMethodType.qris),
          totalPayment: 'Rp102.500',
          servicePrice: 150000,
          platformFee: 5000,
          discountAmount: 52500,
          now: DateTime(2030, 1, 2),
        );
        final firstId = orders.scheduledOrder.orderNumber;
        controller = PaymentFlowController();
        booking.selectDate(DateTime(2030, 1, 4));
        await booking.loadAvailability();
        booking
          ..selectTime('10:00')
          ..updateNote('Catatan pesanan kedua');
        await controller.createOrder(
          booking: booking,
          addresses: addresses,
          orders: orders,
          method: paymentMethodByType(PaymentMethodType.cash),
          totalPayment: 'Rp155.000',
          servicePrice: 150000,
          platformFee: 5000,
          discountAmount: 0,
          now: DateTime(2030, 1, 2),
        );

        expect(orders.scheduledOrders, hasLength(2));
        expect(orders.scheduledOrder.price, 'Rp155.000');
        expect(orders.scheduledOrder.paymentStatus, 'Tunai · Bayar di lokasi');
        expect(orders.selectScheduledOrder(firstId), isTrue);
        expect(orders.scheduledOrder.note, 'Catatan pesanan pertama');
        expect(orders.scheduledOrder.price, 'Rp102.500');
        expect(orders.scheduledOrder.discountAmount, 52500);
        expect(orders.scheduledOrder.paymentMethod, 'QRIS');
        expect(orders.scheduledOrder.scheduledAt?.day, 3);
      },
    );

    test('creates an order from the selected booking and address', () async {
      booking
        ..selectDate(DateTime(2030, 1, 3))
        ..selectTime('16:00')
        ..updateNote('Fokus area dapur');

      final isSameDay = await controller.createOrder(
        booking: booking,
        addresses: addresses,
        orders: orders,
        method: paymentMethodByType(PaymentMethodType.qris),
        totalPayment: 'Rp102.500',
        servicePrice: 150000,
        platformFee: 5000,
        discountAmount: 52500,
        now: DateTime(2030, 1, 2),
      );

      final order = orders.scheduledOrder;
      expect(isSameDay, isFalse);
      expect(order.serviceName, 'Deep Cleaning');
      expect(order.destinationAddress, addresses.selectedAddress!.fullAddress);
      expect(order.scheduledAt, DateTime(2030, 1, 3, 16));
      expect(order.note, 'Fokus area dapur');
      expect(order.paymentMethod, 'QRIS');
      expect(order.servicePrice, 150000);
      expect(order.platformFee, 5000);
      expect(order.discountAmount, 52500);
      expect(order.stage, OrderStatusStage.dikonfirmasi);
      expect(order.hasDestinationCoordinates, isTrue);
      expect(order.arrivalEstimate, contains('16:00 WIB'));
      expect(order.arrivalEstimate, isNot(contains('09:10')));
      expect(order.travelDescription, 'Menunggu cleaner ditugaskan.');
    });

    test('marks a booking on the current date as same-day', () async {
      booking.selectDate(DateTime(2030, 1, 2));
      await booking.loadAvailability();
      booking.selectTime('08:00');

      final isSameDay = await controller.createOrder(
        booking: booking,
        addresses: addresses,
        orders: orders,
        method: paymentMethodByType(PaymentMethodType.cash),
        totalPayment: 'Rp155.000',
        servicePrice: 150000,
        platformFee: 5000,
        discountAmount: 0,
        now: DateTime(2030, 1, 2, 7),
      );

      expect(isSameDay, isTrue);
      expect(orders.scheduledOrder.paymentMethod, 'Tunai');
      expect(orders.scheduledOrder.paymentStatus, 'Tunai · Bayar di lokasi');
    });

    test(
      'rejects a deleted booking address rather than using another address',
      () async {
        final address = addresses.selectedAddress!;
        booking.updateAddress(
          address.toCleaningAddress(),
          addressId: address.id,
        );
        addresses.deleteAddress(address.id);
        orders.completeScheduledOrder();
        await expectLater(
          controller.createOrder(
            booking: booking,
            addresses: addresses,
            orders: orders,
            method: paymentMethodByType(PaymentMethodType.qris),
            totalPayment: 'Rp155.000',
            servicePrice: 150000,
            platformFee: 5000,
            discountAmount: 0,
            now: DateTime(2030, 1, 2),
          ),
          throwsStateError,
        );
        expect(orders.hasScheduledOrder, isFalse);
      },
    );

    test(
      'rejects an empty address book without falling back to a dummy address',
      () async {
        for (final address in addresses.addresses) {
          addresses.deleteAddress(address.id);
        }
        orders.completeScheduledOrder();
        await expectLater(
          controller.createOrder(
            booking: booking,
            addresses: addresses,
            orders: orders,
            method: paymentMethodByType(PaymentMethodType.qris),
            totalPayment: 'Rp155.000',
            servicePrice: 150000,
            platformFee: 5000,
            discountAmount: 0,
            now: DateTime(2030, 1, 2),
          ),
          throwsStateError,
        );
        expect(orders.hasScheduledOrder, isFalse);
      },
    );

    test(
      'rejects mismatched payment totals without creating an order',
      () async {
        orders.completeScheduledOrder();
        await expectLater(
          controller.createOrder(
            booking: booking,
            addresses: addresses,
            orders: orders,
            method: paymentMethodByType(PaymentMethodType.qris),
            totalPayment: 'Rp1',
            servicePrice: 150000,
            platformFee: 5000,
            discountAmount: 0,
            now: DateTime(2030, 1, 2),
          ),
          throwsStateError,
        );
        expect(orders.hasScheduledOrder, isFalse);
      },
    );

    test(
      'keeps the address chosen for this booking on the order and map',
      () async {
        const bookingAddress = AddressModel(
          id: 'booking-address',
          title: 'Jl. Ijen No. 10',
          fullAddress: 'Jl. Ijen No. 10, Klojen, Kota Malang',
          note: 'Pagar hijau',
          type: 'Rumah',
          contactName: 'Krisna',
          phoneNumber: '(+62) 81234567890',
          isPrimary: true,
          latitude: -7.9717,
          longitude: 112.6219,
        );
        const anotherAddress = AddressModel(
          id: 'another-address',
          title: 'Alamat lain',
          fullAddress: 'Jl. Alamat Lain No. 1',
          type: 'Kantor',
          contactName: 'Orang lain',
          phoneNumber: '(+62) 81111111111',
          latitude: -6.2,
          longitude: 106.8,
        );
        addresses.dispose();
        addresses = AddressController(
          initialAddresses: const [bookingAddress, anotherAddress],
        );
        booking.updateAddress(
          bookingAddress.toCleaningAddress(),
          addressId: bookingAddress.id,
        );
        addresses.selectAddress(anotherAddress.id);

        await controller.createOrder(
          booking: booking,
          addresses: addresses,
          orders: orders,
          method: paymentMethodByType(PaymentMethodType.qris),
          totalPayment: 'Rp155.000',
          servicePrice: 150000,
          platformFee: 5000,
          discountAmount: 0,
          now: DateTime(2030, 1, 2),
        );

        final order = orders.scheduledOrder;
        expect(order.destinationAddress, bookingAddress.fullAddress);
        expect(order.destinationSubAddress, bookingAddress.note);
        expect(order.destinationLatitude, bookingAddress.latitude);
        expect(order.destinationLongitude, bookingAddress.longitude);
        expect(order.hasDestinationCoordinates, isTrue);
        expect(order.customerName, bookingAddress.contactName);
        expect(order.customerPhone, bookingAddress.phoneNumber);
      },
    );
  });
}

class _BookingApi extends CustomerBookingApi {
  int createdCount = 0;
  int paidCalls = 0;
  int fetchCalls = 0;
  String status = 'paid';
  bool timeoutPayment = false;
  String? lastPromoCode;
  List<CustomerBookingSummary> serverOrders = [];

  @override
  Future<List<CustomerBookingSummary>> fetchBookings() async => serverOrders;

  @override
  Future<List<BookingSlotInfo>> availability({
    required String date,
    String? serviceId,
  }) async => [
    for (final time in BookingController.availableTimes)
      BookingSlotInfo(time: time, available: true),
  ];

  @override
  Future<CreatedBooking> create({
    required String serviceId,
    required String date,
    required String time,
    String? addressId,
    String notes = '',
    String? promoCode,
  }) async {
    createdCount++;
    lastPromoCode = promoCode;
    return const CreatedBooking(
      id: '42',
      code: 'CG-42',
      status: 'Menunggu Assign',
      totalAmount: 155000,
    );
  }

  @override
  Future<BookingPayment> pay({
    required String bookingId,
    required String method,
  }) async {
    paidCalls++;
    if (timeoutPayment) throw TimeoutException('timed out');
    return _payment();
  }

  @override
  Future<CreatedBooking> fetchBooking(String bookingId) async {
    fetchCalls++;
    return CreatedBooking(
      id: bookingId,
      code: 'CG-42',
      status: 'Menunggu Assign',
      totalAmount: 155000,
      paymentStatus: status,
    );
  }

  @override
  Future<CustomerBookingSummary> fetchBookingSummary(String bookingId) async {
    fetchCalls++;
    return CustomerBookingSummary.fromJson({
      'id': bookingId,
      'code': 'CG-42',
      'date': '2030-01-02',
      'time': '10:00',
      'service': 'Deep Cleaning',
      'servicePrice': 150000,
      'platformFee': 5000,
      'discountAmount': 0,
      'totalAmount': 155000,
      'status': status == 'paid' ? 'confirmed' : 'awaiting_payment',
      'paymentStatus': status,
      'paymentMethod': 'qris',
      'address': 'Jl. Uji',
    });
  }

  BookingPayment _payment() => BookingPayment(
    booking: CreatedBooking(
      id: '42',
      code: 'CG-42',
      status: 'Menunggu Assign',
      totalAmount: 155000,
      paymentStatus: status,
    ),
    status: status,
    checkoutUrl: 'https://app.sandbox.midtrans.com/snap/v4/redirection/token',
    expiresAt: null,
  );
}
