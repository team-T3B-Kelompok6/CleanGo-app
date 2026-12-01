import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/refresh_scroll_physics.dart';
import '../../../shared/widgets/anchored_refresh_indicator.dart';
import '../../../shared/widgets/bottom_navigation.dart';
import '../../../shared/widgets/chatbot_button.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../chatbot/pages/chatbot_page.dart';
import '../data/home_data.dart';
import '../domain/models/popular_service_model.dart';
import '../domain/models/service_category_model.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../message/controllers/message_controller.dart';
import '../../service/controllers/service_controller.dart';
import '../controllers/home_controller.dart';
import '../data/home_catalog.dart';
import '../../service/pages/service_detail_page.dart';
import '../widgets/popular_service_card.dart';
import '../widgets/service_category_item.dart';
import '../widgets/promo_banner_section.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Timer? _homeUpdatesTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<HomeController>().loadFromApi();
      context.read<MessageController>().loadFromApi();
    });
    _startHomeUpdates();
  }

  void _refreshHomeUpdates() {
    unawaited(context.read<HomeController>().loadBanners(background: true));
    unawaited(context.read<MessageController>().loadFromApi());
  }

  void _startHomeUpdates() {
    _homeUpdatesTimer ??= Timer.periodic(
      const Duration(seconds: 20),
      (_) => _refreshHomeUpdates(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      _refreshHomeUpdates();
      _startHomeUpdates();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _homeUpdatesTimer?.cancel();
      _homeUpdatesTimer = null;
    }
  }

  @override
  void dispose() {
    _homeUpdatesTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refresh() {
    return Future.wait([
      context.read<HomeController>().loadFromApi(),
      context.read<ServiceController>().refreshServices(),
      context.read<MessageController>().loadFromApi(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final homeController = context.watch<HomeController>();
    final services = context.watch<ServiceController>().allServices;
    final hasRealApi =
        homeController.hasApi ||
        services.any((service) => RegExp(r'^\d+$').hasMatch(service.id));
    final derivedCategories = HomeCatalog.categories(services);
    final derivedPopular = HomeCatalog.popularServices(services);
    // The backend ranks categories by bookings; fall back to the catalogue when
    // it is unavailable. At most 8 are shown.
    final rankedCategories = HomeCatalog.fromPopularCategories(
      homeController.popularCategories,
      services,
    );
    final catalogCategories = rankedCategories.isNotEmpty
        ? rankedCategories
        : (hasRealApi
              ? derivedCategories
              : (derivedCategories.isEmpty
                    ? HomeData.categories
                    : derivedCategories));
    final catalogPopular = hasRealApi
        ? derivedPopular
        : (derivedPopular.isEmpty ? HomeData.popularServices : derivedPopular);
    final mediaQuery = MediaQuery.of(context);
    final double screenWidth = mediaQuery.size.width;
    final double cardWidth = math.min(256, math.max(224, screenWidth * 0.70));
    final double contentSideInset = math.max(16, (screenWidth - 480) / 2 + 16);
    final double bottomContentSpacing =
        BottomNavigation.contentHeight +
        mediaQuery.viewPadding.bottom +
        ChatbotButton.height +
        40;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Colors.white)),
            Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SafeArea(
                  bottom: false,
                  child: AnchoredRefreshIndicator(
                    onRefresh: _refresh,
                    child: CustomScrollView(
                      physics: refreshScrollPhysics,
                      slivers: [
                        const SliverToBoxAdapter(child: _HomeIntroSection()),
                        SliverToBoxAdapter(
                          child: _ServiceCategoriesSection(
                            categories: catalogCategories,
                            onViewAll: () => _openServices(context),
                            onCategorySelected: (category) =>
                                _openServices(context, category: category),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: _PopularServicesSection(
                            services: catalogPopular,
                            cardWidth: cardWidth,
                            onViewAll: () => _openServices(context),
                            onServiceSelected: (serviceId) =>
                                _openServiceDetail(context, serviceId),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: SizedBox(height: bottomContentSpacing),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (CustomerTabScope.maybeOf(context) == null)
              Positioned(
                right: contentSideInset,
                bottom:
                    BottomNavigation.contentHeight +
                    mediaQuery.viewPadding.bottom +
                    12,
                child: ChatbotButton(onTap: () => _openChatbot(context)),
              ),
          ],
        ),
        bottomNavigationBar: BottomNavigation(
          currentIndex: 0,
          showOrderBadge: false,
          onDestinationSelected: (index) {
            if (index == 1) {
              _openServices(context);
            } else if (index == 2) {
              Navigator.pushNamed(context, AppRoutes.orders);
            } else if (index == 3) {
              Navigator.pushNamed(context, AppRoutes.messages);
            } else if (index == 4) {
              Navigator.pushNamed(context, AppRoutes.profile);
            }
          },
        ),
      ),
    );
  }

  void _openServices(BuildContext context, {String? category}) {
    context.read<ServiceController>().openCategory(category);
    CustomerTabScope.open(context, 1, AppRoutes.services);
  }

  void _openChatbot(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ChatbotPage()));
  }

  void _openServiceDetail(BuildContext context, String? serviceId) {
    final controller = context.read<ServiceController>();
    final service = controller.findServiceById(serviceId);

    if (service == null) {
      _openServices(context);
      return;
    }

    controller.selectService(service);
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ServiceDetailPage()));
  }
}

class _HomeIntroSection extends StatelessWidget {
  const _HomeIntroSection();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFF2FBFA),
            Color(0xFFF2FBFA),
            Color(0xFFE5FAF7),
            Color(0xFFD8F7F3),
          ],
          stops: [0, 0.52, 0.75, 1],
        ),
      ),
      child: Column(
        children: [
          _HomeHeader(),
          PromoBannerSection(
            bannerPaths: context.watch<HomeController>().banners,
            status: context.watch<HomeController>().bannerStatus,
            onRetry: context.read<HomeController>().loadBanners,
          ),
        ],
      ),
    );
  }
}

class _ServiceCategoriesSection extends StatelessWidget {
  const _ServiceCategoriesSection({
    required this.categories,
    required this.onViewAll,
    required this.onCategorySelected,
  });

  final List<ServiceCategoryModel> categories;
  final VoidCallback onViewAll;
  final ValueChanged<String> onCategorySelected;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFD8F7F3),
            Color(0xFFCFF5F0),
            Color(0xFFC5F0EA),
            Color(0xFFDDF7F3),
            Color(0xFFF5FCFB),
            Colors.white,
          ],
          stops: [0, 0.18, 0.55, 0.78, 0.92, 1],
        ),
      ),
      child: Column(
        children: [
          _SectionHeader(
            title: 'Layanan',
            actionLabel: 'Lihat semua',
            bottomPadding: 12,
            onActionPressed: onViewAll,
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: categories.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 8,
              mainAxisExtent: 82,
            ),
            itemBuilder: (context, index) {
              final category = categories[index];
              return ServiceCategoryItem(
                iconPath: category.iconPath,
                label: category.label,
                accentText: category.accentText,
                onTap: () => onCategorySelected(category.label),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatefulWidget {
  const _HomeHeader();

  @override
  State<_HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends State<_HomeHeader> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<MessageController>().loadFromApi());
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileController>().profile;
    final greetingName = profile.fullName.isNotEmpty ? profile.fullName : '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primaryBorder,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0D000000),
                        offset: Offset(0, 1),
                        blurRadius: 2,
                      ),
                    ],
                  ),
                  child: UserAvatar(
                    source: profile.avatarUrl,
                    size: 44,
                    previewLabel: 'foto profil',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              greetingName.isEmpty
                                  ? 'Halo'
                                  : 'Halo, $greetingName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.heading,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                height: 1.33,
                              ),
                            ),
                          ),
                          SizedBox(width: 4),
                          Text(
                            '👋',
                            style: TextStyle(fontSize: 18, height: 1.33),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      _LocationLabel(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Notifikasi',
            child: InkWell(
              onTap: () =>
                  CustomerTabScope.open(context, 3, AppRoutes.messages),
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SvgPicture.asset(
                        'assets/icons/notification.svg',
                        width: 15,
                        height: 19,
                      ),
                      if (context.watch<MessageController>().unreadCount > 0)
                        const Positioned(
                          key: ValueKey('notification-unread-badge'),
                          right: 8,
                          top: 8,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppColors.notification,
                              shape: BoxShape.circle,
                            ),
                            child: SizedBox(width: 10, height: 10),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationLabel extends StatelessWidget {
  const _LocationLabel();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.asset('assets/icons/location.svg', width: 10, height: 12),
        const SizedBox(width: 4),
        const Text(
          'Malang',
          style: TextStyle(
            color: AppColors.body,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            height: 1.33,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.bottomPadding,
    required this.onActionPressed,
  });

  final String title;
  final String actionLabel;
  final double bottomPadding;
  final VoidCallback onActionPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.sectionHeading,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 1.18,
            ),
          ),
          TextButton(
            onPressed: onActionPressed,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaryAction,
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.54,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PopularServicesSection extends StatelessWidget {
  const _PopularServicesSection({
    required this.services,
    required this.cardWidth,
    required this.onViewAll,
    required this.onServiceSelected,
  });

  final List<PopularServiceModel> services;
  final double cardWidth;
  final VoidCallback onViewAll;
  final ValueChanged<String> onServiceSelected;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Layanan Populer',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.heading,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            height: 1.33,
                          ),
                        ),
                        Text(
                          'Paling sering dipesan minggu ini',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.body,
                            fontSize: 12,
                            height: 1.33,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: onViewAll,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Lihat Semua',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.43,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 314,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: services.length,
                separatorBuilder: (_, _) => const SizedBox(width: 16),
                itemBuilder: (context, index) {
                  final service = services[index];
                  return PopularServiceCard(
                    width: cardWidth,
                    service: service,
                    onTap: () => onServiceSelected(service.serviceId),
                    onAdd: () => onServiceSelected(service.serviceId),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
