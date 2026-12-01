import 'package:cleango_app/shared/widgets/chatbot_button.dart';
import 'package:cleango_app/core/constants/app_routes.dart';
import 'package:cleango_app/core/theme/app_theme.dart';
import 'package:cleango_app/features/address/controllers/address_controller.dart';
import 'package:cleango_app/features/booking/controllers/booking_controller.dart';
import 'package:cleango_app/features/booking/domain/models/cleaning_address.dart';
import 'package:cleango_app/features/booking/pages/booking_page.dart';
import 'package:cleango_app/features/checkout/pages/checkout_page.dart';
import 'package:cleango_app/features/message/pages/messages_page.dart';
import 'package:cleango_app/features/message/controllers/message_controller.dart';
import 'package:cleango_app/features/onboarding/pages/onboarding_page.dart';
import 'package:cleango_app/features/onboarding/pages/splash_page.dart';
import 'package:cleango_app/features/order/controllers/order_controller.dart';
import 'package:cleango_app/features/order/pages/orders_page.dart';
import 'package:cleango_app/features/profile/controllers/profile_controller.dart';
import 'package:cleango_app/features/profile/pages/profile_page.dart';
import 'package:cleango_app/core/storage/token_storage.dart';
import 'package:cleango_app/features/service/controllers/service_controller.dart';
import 'package:cleango_app/features/service/domain/models/service_model.dart';
import 'package:cleango_app/features/service/pages/service_detail_page.dart';
import 'package:cleango_app/features/service/pages/service_list_page.dart';
import 'package:cleango_app/features/service/widgets/service_card.dart';
import 'package:cleango_app/features/home/controllers/home_controller.dart';
import 'package:cleango_app/features/support/controllers/support_controller.dart';
import 'package:cleango_app/main.dart' as startup;
import 'package:cleango_app/shared/widgets/bottom_navigation.dart';
import 'package:cleango_app/shared/widgets/customer_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FakeTokenStorage implements TokenStorage {
  final _tokens = <String, String>{};
  final _expires = <String, DateTime>{};

  @override
  Future<void> writeAccessToken(String token) async =>
      _tokens['access'] = token;

  @override
  Future<String?> readAccessToken() async => _tokens['access'];

  @override
  Future<void> writeRefreshToken(String token) async =>
      _tokens['refresh'] = token;

  @override
  Future<String?> readRefreshToken() async => _tokens['refresh'];

  @override
  Future<void> writeExpiresAt(DateTime expiresAt) async =>
      _expires['at'] = expiresAt;

  @override
  Future<DateTime?> readExpiresAt() async => _expires['at'];

  @override
  Future<void> clearSession() async {
    _tokens.clear();
    _expires.clear();
  }
}

void main() {
  testWidgets('first launch advances from the startup splash to onboarding', (
    tester,
  ) async {
    final previousPreferences = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() {
      SharedPreferencesAsyncPlatform.instance = previousPreferences;
    });
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    FlutterSecureStorage.setMockInitialValues({});

    await startup.main();
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 9));
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (widget) => widget is SplashPage && !widget.visualOnly,
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  Widget buildHome() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ServiceController(
            initialServices: [
              const ServiceModel(
                id: 'uji-layanan',
                title: 'Layanan Uji',
                description: 'Layanan sintetis untuk uji navigasi',
                duration: '±1 jam',
                price: 'Rp100.000',
                category: 'Rumah',
                imagePath: 'assets/images/service_detail_hero.jpeg',
                detail: ServiceDetailModel(
                  heroImagePath: 'assets/images/service_detail_hero.jpeg',
                  description: 'Deskripsi layanan untuk uji navigasi.',
                  rating: '5.0',
                  reviewCount: '0 ulasan',
                  satisfactionPercentage: 100,
                  benefits: <String>['Manfaat uji navigasi'],
                  reviews: <ServiceReviewModel>[],
                ),
              ),
            ],
          ),
        ),
        ChangeNotifierProvider(create: (_) => BookingController()),
        ChangeNotifierProvider(create: (_) => AddressController()),
        ChangeNotifierProvider(create: (_) => ProfileController()),
        ChangeNotifierProvider(create: (_) => SupportController()),
        ChangeNotifierProvider(create: (_) => HomeController()),
        ChangeNotifierProvider(create: (_) => OrderController()),
        ChangeNotifierProvider(create: (_) => MessageController()),
        Provider<TokenStorage>(create: (_) => _FakeTokenStorage()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const CustomerTabs(),
        routes: {
          AppRoutes.services: (_) => const ServiceListPage(),
          AppRoutes.orders: (_) => const OrdersPage(),
          AppRoutes.messages: (_) => const MessagesPage(),
          AppRoutes.profile: (_) => const ProfilePage(),
        },
      ),
    );
  }

  Future<void> disposeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  Future<void> finishNavigation(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('switches main tabs without replacing the footer', (
    tester,
  ) async {
    await tester.pumpWidget(buildHome());
    final indicator = find.byKey(const ValueKey('active-tab-indicator'));
    final element = tester.element(indicator);
    await tester.tap(find.text('Layanan').last);
    await tester.pump();
    expect(find.byType(ServiceListPage), findsOneWidget);
    expect(tester.element(indicator), same(element));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(ServiceListPage), findsNothing);
    expect(tester.element(indicator), same(element));
    await disposeApp(tester);
  });

  testWidgets('slides from the corresponding side and keeps Boo fixed', (
    tester,
  ) async {
    await tester.pumpWidget(buildHome());
    final boo = find.byType(ChatbotButton);
    final booState = tester.state(boo);
    final booPosition = tester.getTopLeft(boo);
    final footer = find.ancestor(
      of: find.byKey(const ValueKey('active-tab-indicator')),
      matching: find.byType(BottomNavigation),
    );
    final footerPosition = tester.getRect(footer);
    final slide = find.byWidgetPredicate(
      (widget) => widget is SlideTransition && widget.child is CustomerTabScope,
    );
    Offset shift() => tester.widget<SlideTransition>(slide).position.value;

    for (final (tab, direction) in [('Layanan', 1), ('Beranda', -1)]) {
      await tester.tap(find.text(tab).last);
      await tester.pump();
      expect(shift().dx * direction, greaterThan(0));
      expect(shift().dy, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(shift().dx * direction, greaterThan(0));
      expect(shift().dy, 0);
      expect(tester.state(boo), same(booState));
      expect(tester.getTopLeft(boo), booPosition);
      expect(tester.getRect(footer), footerPosition);
      await tester.pump(const Duration(milliseconds: 300));
      expect(shift(), Offset.zero);
    }
    await disposeApp(tester);
  });
  testWidgets('keeps the footer fixed while the services list scrolls', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(buildHome());

    final dot = find.byKey(const ValueKey('active-tab-indicator'));
    final initialY = tester.getCenter(dot).dy;
    await tester.tap(find.text('Layanan').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    expect(tester.getCenter(dot).dy, initialY);
    await tester.pump(const Duration(milliseconds: 400));

    final scrollable = find
        .descendant(
          of: find.byType(ServiceListPage),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = tester.state<ScrollableState>(scrollable).position;
    final footer = find.ancestor(
      of: dot,
      matching: find.byType(BottomNavigation),
    );
    final footerBefore = tester.getRect(footer);
    final contentBefore = position.pixels;
    await tester.drag(scrollable, const Offset(0, -180));
    await tester.pump();
    expect(position.pixels, greaterThan(contentBefore));
    expect(tester.getRect(footer), footerBefore);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getRect(footer), footerBefore);
    await disposeApp(tester);
  });

  testWidgets('opens the selected category from Home', (tester) async {
    await tester.pumpWidget(buildHome());
    await tester.tap(find.text('Rumah').first);
    await finishNavigation(tester);
    final page = find.byType(ServiceListPage);
    expect(page, findsOneWidget);
    expect(
      tester.element(page).read<ServiceController>().selectedFilter,
      'Rumah',
    );
    expect(find.byType(ServiceCard), findsOneWidget);
    expect(find.byType(ServiceDetailPage), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('opens the service, booking, and checkout flow from Home', (
    tester,
  ) async {
    await tester.pumpWidget(buildHome());

    await tester.tap(find.text('Layanan').last);
    await finishNavigation(tester);
    expect(find.byType(ServiceListPage), findsOneWidget);

    await tester.tap(find.byType(ServiceCard).first);
    await finishNavigation(tester);
    expect(find.byType(ServiceDetailPage), findsOneWidget);

    final orderNow = find.text('Pesan Sekarang');
    await tester.ensureVisible(orderNow);
    await tester.tap(orderNow);
    await finishNavigation(tester);
    expect(find.byType(BookingPage), findsOneWidget);

    final bookingController =
        tester.element(find.byType(BookingPage)).read<BookingController>()
          ..selectDate(DateTime.now().add(const Duration(days: 1)))
          ..selectTime('10:00');
    await tester.pump();

    await tester.tap(find.text('Lanjut ke Checkout'));
    await finishNavigation(tester);
    expect(find.byType(CheckoutPage), findsNothing);
    expect(find.text('Tambahkan alamat terlebih dahulu.'), findsOneWidget);

    bookingController.updateAddress(
      const CleaningAddress(
        label: 'Rumah',
        street: 'Jl. Uji No. 1',
        city: 'Kota Uji',
        landmark: '',
        customerName: 'Pemilik Uji',
        phoneNumber: '081200000001',
      ),
      addressId: 'uji-1',
    );
    await tester.pump();

    await tester.tap(find.text('Lanjut ke Checkout'));
    await finishNavigation(tester);
    expect(find.byType(CheckoutPage), findsOneWidget);

    await disposeApp(tester);
  });

  for (final destination in <(String, Type)>[
    ('Pesanan', OrdersPage),
    ('Notifikasi', MessagesPage),
    ('Akun', ProfilePage),
  ]) {
    testWidgets('opens ${destination.$1} from Home bottom navigation', (
      tester,
    ) async {
      await tester.pumpWidget(buildHome());

      await tester.tap(find.text(destination.$1).last);
      await finishNavigation(tester);

      expect(find.byType(destination.$2), findsOneWidget);
      await disposeApp(tester);
    });
  }
}
