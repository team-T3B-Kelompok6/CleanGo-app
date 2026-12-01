import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/notifications/open_booking_notification.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/refresh_scroll_physics.dart';
import '../../../shared/widgets/anchored_refresh_indicator.dart';
import '../../../shared/widgets/bottom_navigation.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/chatbot_button.dart';
import '../../chatbot/pages/chatbot_page.dart';
import '../controllers/message_controller.dart';
import '../domain/models/message_notification_model.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({this.onMessageTap, super.key});

  final ValueChanged<MessageNotificationModel>? onMessageTap;

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  late final MessageController _controller;

  @override
  void initState() {
    super.initState();
    _controller = context.read<MessageController>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.loadFromApi();
    });
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final contentSideInset = ((mediaQuery.size.width - 480) / 2 + 16).clamp(
      16.0,
      double.infinity,
    );
    final bottomSpacing =
        BottomNavigation.contentHeight + mediaQuery.viewPadding.bottom + 88;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final visibleMessages = _controller.visibleMessages;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: AppColors.screenBackground,
            statusBarIconBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.white,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          child: Scaffold(
            extendBody: true,
            backgroundColor: AppColors.screenBackground,
            body: Stack(
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        children: [
                          _MessagesHeader(
                            unreadCount: _controller.unreadCount,
                            onMarkAllRead: _controller.markAllAsRead,
                          ),
                          _MessageTabs(
                            selectedTab: _controller.selectedTab,
                            hasUnread: _controller.hasUnread,
                            onSelected: _controller.selectTab,
                          ),
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              switchInCurve: Curves.easeOut,
                              switchOutCurve: Curves.easeIn,
                              child: visibleMessages.isEmpty
                                  ? AnchoredRefreshIndicator(
                                      onRefresh: _controller.loadFromApi,
                                      child: ListView(
                                        physics: refreshScrollPhysics,
                                        children: [
                                          _EmptyMessages(
                                            tab: _controller.selectedTab,
                                          ),
                                        ],
                                      ),
                                    )
                                  : AnchoredRefreshIndicator(
                                      onRefresh: _controller.loadFromApi,
                                      child: ListView.separated(
                                        key: ValueKey(_controller.selectedTab),
                                        physics: refreshScrollPhysics,
                                        padding: EdgeInsets.fromLTRB(
                                          16,
                                          16,
                                          16,
                                          bottomSpacing,
                                        ),
                                        itemCount: visibleMessages.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(height: 12),
                                        itemBuilder: (context, index) {
                                          final message =
                                              visibleMessages[index];
                                          return _MessageNotificationCard(
                                            message: message,
                                            onTap: () async {
                                              final result = _controller
                                                  .markAsRead(message.id);
                                              widget.onMessageTap?.call(
                                                message,
                                              );
                                              if (widget.onMessageTap == null &&
                                                  message.bookingId != null) {
                                                await openBookingNotification(
                                                  context,
                                                  type: message.type,
                                                  bookingId: message.bookingId,
                                                );
                                              }
                                              if (!await result &&
                                                  context.mounted) {
                                                AppNotice.show(
                                                  context,
                                                  'Status baca belum tersimpan. Periksa koneksi lalu tekan pesan lagi.',
                                                  type: AppNoticeType.error,
                                                );
                                              }
                                            },
                                          );
                                        },
                                      ),
                                    ),
                            ),
                          ),
                        ],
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
              currentIndex: 3,
              showOrderBadge: false,
              onDestinationSelected: (index) =>
                  _handleNavigation(context, index),
            ),
          ),
        );
      },
    );
  }

  void _handleNavigation(BuildContext context, int index) {
    if (index == 0) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
    } else if (index == 1) {
      Navigator.pushReplacementNamed(context, AppRoutes.services);
    } else if (index == 2) {
      Navigator.pushReplacementNamed(context, AppRoutes.orders);
    } else if (index == 4) {
      Navigator.pushReplacementNamed(context, AppRoutes.profile);
    }
  }

  void _openChatbot(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ChatbotPage()));
  }
}

class _MessagesHeader extends StatelessWidget {
  const _MessagesHeader({required this.unreadCount, this.onMarkAllRead});

  final int unreadCount;
  final VoidCallback? onMarkAllRead;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Notifikasi',
                  style: TextStyle(
                    color: AppColors.slate900,
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              if (unreadCount > 0)
                DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.primaryAction,
                    borderRadius: BorderRadius.all(Radius.circular(999)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      '$unreadCount Baru',
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (unreadCount > 0)
            TextButton(
              onPressed: onMarkAllRead,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Tandai semua terbaca'),
            ),
        ],
      ),
    );
  }
}

class _EmptyMessages extends StatelessWidget {
  const _EmptyMessages({required this.tab});

  final MessageTab tab;

  @override
  Widget build(BuildContext context) {
    final (title, description) = switch (tab) {
      MessageTab.orders => (
        'Belum ada pesan pesanan',
        'Perubahan status pesanan dan pembayaran akan muncul di sini.',
      ),
      MessageTab.promo => (
        'Belum ada promo',
        'Promo dan penawaran baru untuk Anda akan muncul di sini.',
      ),
      MessageTab.all => (
        'Belum ada notifikasi',
        'Pesan tentang pesanan, pembayaran, dan promo akan muncul di sini.',
      ),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.notifications_none_rounded,
              size: 56,
              color: AppColors.slate400,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.slate900,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.slate500,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageTabs extends StatelessWidget {
  const _MessageTabs({
    required this.selectedTab,
    required this.hasUnread,
    required this.onSelected,
  });

  final MessageTab selectedTab;
  final bool Function(MessageTab) hasUnread;
  final ValueChanged<MessageTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.slate100)),
      ),
      child: Row(
        children: [
          _MessageTabButton(
            label: 'Semua',
            selected: selectedTab == MessageTab.all,
            unread: hasUnread(MessageTab.all),
            onTap: () => onSelected(MessageTab.all),
          ),
          _MessageTabButton(
            label: 'Pesanan',
            selected: selectedTab == MessageTab.orders,
            unread: hasUnread(MessageTab.orders),
            onTap: () => onSelected(MessageTab.orders),
          ),
          _MessageTabButton(
            label: 'Promo',
            selected: selectedTab == MessageTab.promo,
            unread: hasUnread(MessageTab.promo),
            onTap: () => onSelected(MessageTab.promo),
          ),
        ],
      ),
    );
  }
}

class _MessageTabButton extends StatelessWidget {
  const _MessageTabButton({
    required this.label,
    required this.selected,
    required this.unread,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: 'Tab $label',
        value: unread ? 'Ada notifikasi belum dibaca' : null,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 50,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: selected
                              ? AppColors.primaryAction
                              : AppColors.slate400,
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ),
                    if (unread) ...[
                      const SizedBox(width: 6),
                      DecoratedBox(
                        key: ValueKey('unread-tab-$label'),
                        decoration: const BoxDecoration(
                          color: AppColors.primaryAction,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: 7),
                      ),
                    ],
                  ],
                ),
                if (selected)
                  const Positioned(
                    left: 24,
                    right: 24,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.primaryAction,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(99),
                        ),
                      ),
                      child: SizedBox(height: 3),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageNotificationCard extends StatelessWidget {
  const _MessageNotificationCard({required this.message, required this.onTap});

  final MessageNotificationModel message;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = _notificationAccent(message);
    final backgroundColor = message.isUnread
        ? Color.alphaBlend(accent.withValues(alpha: 0.08), Colors.white)
        : Colors.white;
    final borderColor = message.isUnread
        ? accent.withValues(alpha: 0.24)
        : AppColors.slate100;

    return Semantics(
      button: onTap != null,
      label: '${message.title}. ${message.description}',
      value: message.isUnread ? 'Belum dibaca' : 'Sudah dibaca',
      child: Material(
        key: ValueKey('notification-${message.id}'),
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
        elevation: 0,
        shadowColor: const Color(0x120F172A),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MessageIcon(message: message, color: accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              message.title,
                              style: const TextStyle(
                                color: AppColors.slate900,
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                height: 1.35,
                              ),
                            ),
                          ),
                          if (message.isUnread) ...[
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: accent,
                                  shape: BoxShape.circle,
                                ),
                                child: const SizedBox.square(dimension: 8),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        message.description,
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            message.timeLabel,
                            style: const TextStyle(
                              color: AppColors.slate400,
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              height: 1.3,
                            ),
                          ),
                          if (message.badge != null)
                            _MessageBadge(label: message.badge!, color: accent),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageIcon extends StatelessWidget {
  const _MessageIcon({required this.message, required this.color});

  final MessageNotificationModel message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final icon = switch (message.iconType) {
      MessageIconType.delivery => Icons.directions_bike_outlined,
      MessageIconType.confirmed => Icons.check_circle_outline_rounded,
      MessageIconType.delayed => Icons.warning_amber_rounded,
      MessageIconType.payment => Icons.verified_outlined,
      MessageIconType.promo => Icons.card_giftcard_rounded,
      MessageIconType.rating => Icons.star_rounded,
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(
        dimension: 42,
        child: Icon(icon, size: 22, color: color),
      ),
    );
  }
}

class _MessageBadge extends StatelessWidget {
  const _MessageBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_rounded, size: 11, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontFamily: AppTheme.fontFamily,
                fontSize: 9,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _notificationAccent(MessageNotificationModel message) {
  if (message.isWarning) return AppColors.notification;
  return switch (message.iconType) {
    MessageIconType.delayed => AppColors.notification,
    MessageIconType.promo => const Color(0xFF7C3AED),
    MessageIconType.rating => const Color(0xFFA16207),
    MessageIconType.payment => const Color(0xFF2563EB),
    MessageIconType.delivery || MessageIconType.confirmed => AppColors.primary,
  };
}
