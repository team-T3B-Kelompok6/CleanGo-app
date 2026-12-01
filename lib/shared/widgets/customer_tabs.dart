import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/chatbot/pages/chatbot_page.dart';
import '../../features/home/pages/home_page.dart';
import '../../features/message/pages/messages_page.dart';
import '../../features/order/pages/orders_page.dart';
import '../../features/profile/pages/profile_page.dart';
import '../../features/service/controllers/service_controller.dart';
import '../../features/service/pages/service_list_page.dart';
import 'bottom_navigation.dart';
import 'chatbot_button.dart';

class CustomerTabs extends StatefulWidget {
  const CustomerTabs({this.initialIndex = 0, super.key});

  final int initialIndex;

  @override
  State<CustomerTabs> createState() => _CustomerTabsState();
}

class _CustomerTabsState extends State<CustomerTabs>
    with SingleTickerProviderStateMixin {
  late int _index = widget.initialIndex;
  late final _transition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: 1,
  );
  late final _eased = _transition.drive(CurveTween(curve: Curves.easeOutCubic));
  final _slideOffset = Tween<Offset>(begin: Offset.zero, end: Offset.zero);
  late final _slide = _eased.drive(_slideOffset);
  late final _opacity = _eased.drive(Tween<double>(begin: 0.55, end: 1));

  void _select(int index) {
    if (_index == index) return;
    _slideOffset.begin = Offset(index > _index ? 0.06 : -0.06, 0);
    setState(() => _index = index);
    if (MediaQuery.disableAnimationsOf(context)) {
      _transition.value = 1;
    } else {
      _transition.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _transition.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const pages = [
      HomePage(),
      ServiceListPage(),
      OrdersPage(),
      MessagesPage(),
      ProfilePage(),
    ];
    final media = MediaQuery.of(context);
    final booRight = ((media.size.width - 480) / 2 + 16).clamp(
      16.0,
      double.infinity,
    );
    return PopScope(
      canPop: _index == widget.initialIndex,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(widget.initialIndex);
      },
      child: Scaffold(
        extendBody: true,
        body: Stack(
          fit: StackFit.expand,
          children: [
            FadeTransition(
              opacity: _opacity,
              child: SlideTransition(
                position: _slide,
                child: CustomerTabScope(
                  onSelect: _select,
                  child: pages[_index],
                ),
              ),
            ),
            Positioned(
              right: booRight,
              bottom:
                  BottomNavigation.contentHeight +
                  media.viewPadding.bottom +
                  12,
              child: ChatbotButton(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const ChatbotPage()),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomNavigation(
          currentIndex: _index,
          onDestinationSelected: (index) {
            if (index == 1 && _index != 1) {
              context.read<ServiceController>().openCategory(null);
            }
            _select(index);
          },
        ),
      ),
    );
  }
}
