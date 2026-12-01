import 'package:cleango_app/features/service/data/service_repository.dart';
import 'package:cleango_app/features/service/controllers/service_controller.dart';
import 'package:cleango_app/features/service/data/customer_service_remote_data_source.dart';
import 'package:cleango_app/features/service/domain/models/service_model.dart';
import 'package:cleango_app/features/service/pages/service_detail_page.dart';
import 'package:cleango_app/features/service/pages/service_list_page.dart';
import 'package:cleango_app/features/service/widgets/service_card.dart';
import 'package:cleango_app/features/service/widgets/service_icon.dart';
import 'package:cleango_app/shared/widgets/photo_preview.dart';
import 'package:cleango_app/shared/widgets/remote_or_asset_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeDetailApi extends CustomerServiceDetailApi {
  _FakeDetailApi({this.result, this.fail = false});

  final ServiceModel? result;
  final bool fail;
  int calls = 0;

  @override
  Future<ServiceModel?> fetchDetail(String serviceId) async {
    calls++;
    if (fail) throw StateError('jaringan mati');
    return result;
  }
}

class _CatalogueRepository implements ServiceRepository {
  @override
  ServiceRemoteDataSource? get remote => null;
  @override
  Stream<List<ServiceModel>> watchServices() => const Stream.empty();

  @override
  Future<List<ServiceModel>> readServices() async => const [_plain];

  @override
  Future<void> seedDefaultsIfEmpty(List<ServiceModel> services) async {}

  @override
  Future<bool> refresh() async => true;
}

const _plain = ServiceModel(
  id: '7',
  title: 'Basic Home Cleaning',
  description: 'Pembersihan rutin. Cocok untuk perawatan mingguan.',
  duration: '2 jam',
  price: 'Rp100.000',
  category: 'Rumah',
  iconPath: 'assets/icons/home.svg',
);

const _detailed = ServiceModel(
  id: '7',
  title: 'Basic Home Cleaning',
  description: 'Pembersihan rutin',
  duration: '2 jam',
  price: 'Rp100.000',
  category: 'Rumah',
  iconPath: 'assets/icons/home.svg',
  detail: ServiceDetailModel(
    heroImagePath: 'assets/icons/home.svg',
    description: 'Pembersihan rutin',
    rating: '-',
    reviewCount: '0',
    satisfactionPercentage: 0,
    benefits: ['Menyapu dan mengepel lantai'],
    reviews: [],
  ),
);

void main() {
  testWidgets(
    'foto layanan diprioritaskan dan gambar kategori mengisi layanan tanpa foto',
    (tester) async {
      const categoryPicture = 'https://example.test/kamar-kos.webp';
      const servicePicture = 'assets/images/no_active_promos.png';
      final data = {
        'id': 2,
        'name': 'Kost Room Cleaning',
        'categoryName': 'Kamar & Kos',
        'categoryIconUrl': categoryPicture,
      };
      Future<void> showCard(Map<String, dynamic> json) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ServiceCard(
                service: CustomerServiceRemoteDataSource.toServiceModel(json),
                onTap: () {},
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await showCard({...data, 'imageUrl': servicePicture});
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is RemoteOrAssetImage && widget.source == servicePicture,
        ),
        findsOneWidget,
      );
      await showCard(data);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is ServiceIcon && widget.path == categoryPicture,
        ),
        findsOneWidget,
      );
      await showCard({...data, 'categoryIconUrl': null});
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is ServiceIcon &&
              widget.path == 'assets/icons/service_kamar.png',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'kartu layanan menampilkan kalimat pertama dan detail tetap lengkap',
    (tester) async {
      final controller = ServiceController(initialServices: const [_plain]);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: controller,
          child: const MaterialApp(home: ServiceListPage()),
        ),
      );
      await tester.pump();
      expect(find.text('Pembersihan rutin.'), findsOneWidget);
      expect(find.text(_plain.description), findsNothing);
      await tester.tap(find.text(_plain.title));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(_plain.description), findsOneWidget);
    },
  );

  testWidgets('foto Detail Layanan terbuka penuh tanpa terpotong', (
    tester,
  ) async {
    final controller = ServiceController(initialServices: const [_detailed])
      ..selectService(_detailed);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: const MaterialApp(home: ServiceDetailPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PhotoPreview));
    await tester.pumpAndSettle();
    final photo = tester.widget<RemoteOrAssetImage>(
      find.descendant(
        of: find.byType(InteractiveViewer),
        matching: find.byType(RemoteOrAssetImage),
      ),
    );
    expect(photo.source, _detailed.detail!.heroImagePath);
    expect(photo.fit, BoxFit.contain);
    await tester.tap(find.byTooltip('Tutup pratinjau'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('ulasan tersedia ketika refresh hanya membawa data katalog', (
    tester,
  ) async {
    final service = CustomerServiceRemoteDataSource.toServiceModel({
      'id': 2,
      'name': 'Kost Room Cleaning',
      'categoryName': 'Kamar & Kos',
      'rating': 5,
      'reviewCount': 3,
    });
    expect(service.detail, isNull);
    final controller = ServiceController(initialServices: [service])
      ..selectService(service);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: const MaterialApp(home: ServiceDetailPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ulasan Pengguna'), findsOneWidget);
    expect(find.textContaining('3 ulasan'), findsWidgets);
  });

  group('ServiceController.loadServiceDetail', () {
    test('enriches the selected service with backend inclusions', () async {
      final api = _FakeDetailApi(result: _detailed);
      final controller = ServiceController(
        initialServices: const [_plain],
        detailApi: api,
      );

      controller.selectService(_plain);
      await Future<void>.delayed(Duration.zero);

      expect(api.calls, 1);
      expect(controller.selectedService?.detail?.benefits, [
        'Menyapu dan mengepel lantai',
      ]);
      expect(controller.findServiceById('7')?.detail?.benefits, isNotEmpty);
    });

    test(
      'keeps and reloads the selected inclusions through a catalogue refresh',
      () async {
        final api = _FakeDetailApi(result: _detailed);
        final controller = ServiceController(
          repository: _CatalogueRepository(),
          initialServices: const [_plain],
          detailApi: api,
        );
        addTearDown(controller.dispose);
        controller.selectService(_plain);
        await Future<void>.delayed(Duration.zero);
        final observed = <List<String>?>[];
        controller.addListener(
          () => observed.add(controller.selectedService?.detail?.benefits),
        );

        expect(await controller.refreshServices(), isTrue);
        expect(api.calls, 2);
        expect(observed, isNotEmpty);
        expect(observed, everyElement(['Menyapu dan mengepel lantai']));
      },
    );
    test('only fetches a service detail once', () async {
      final api = _FakeDetailApi(result: _detailed);
      final controller = ServiceController(
        initialServices: const [_plain],
        detailApi: api,
      );

      controller.selectService(_plain);
      await Future<void>.delayed(Duration.zero);
      await controller.loadServiceDetail('7');

      expect(api.calls, 1);
    });

    test('keeps the plain service when the detail request fails', () async {
      final api = _FakeDetailApi(fail: true);
      final controller = ServiceController(
        initialServices: const [_plain],
        detailApi: api,
      );

      await controller.loadServiceDetail('7');

      expect(controller.findServiceById('7')?.detail, isNull);
    });

    test('does nothing without a configured detail api', () async {
      final controller = ServiceController(initialServices: const [_plain]);

      await controller.loadServiceDetail('7');

      expect(controller.findServiceById('7')?.detail, isNull);
    });
  });
}
