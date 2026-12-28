import 'package:flutter/material.dart';

import 'screens/addons_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/subscription_screen.dart';
import 'services/kitchen_store.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  final store = KitchenStore();
  await store.initialize();
  runApp(ThreeMonkeysApp(store: store));
}

class ThreeMonkeysApp extends StatelessWidget {
  final KitchenStore store;
  const ThreeMonkeysApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return MaterialApp(
          title: 'Three Monkeys',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.buildTheme(),
          home: store.user == null
              ? AuthScreen(store: store)
              : MainShell(store: store),
        );
      },
    );
  }
}

class MainShell extends StatefulWidget {
  final KitchenStore store;
  const MainShell({super.key, required this.store});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;
  final List<int> _tabHistory = [];

  void _switchTab(int idx) {
    if (idx == _tabIndex) return;
    setState(() {
      if (_tabHistory.isEmpty || _tabHistory.last != _tabIndex) {
        _tabHistory.add(_tabIndex);
      }
      _tabIndex = idx;
    });
  }

  void _handleBackFromTab() {
    setState(() {
      if (_tabHistory.isNotEmpty) {
        _tabIndex = _tabHistory.removeLast();
      } else {
        _tabIndex = 0;
      }
    });
  }

  void _openAddonsFromTop() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: AppColors.creamBg,
          body: AnimatedBuilder(
            animation: widget.store,
            builder: (_, _) => AddonsScreen(
              store: widget.store,
              onBack: () {
                if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
              },
              onGoToPlans: () {
                if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
                _switchTab(1);
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        store: widget.store,
        onGoToPlans: () => _switchTab(1),
        onGoToAddons: _openAddonsFromTop,
      ),
      SubscriptionScreen(
        store: widget.store,
        onBack: _handleBackFromTab,
      ),
      ProfileScreen(
        store: widget.store,
        onGoToPlans: () => _switchTab(1),
        onBack: _handleBackFromTab,
      ),
    ];

    return PopScope(
      canPop: _tabIndex == 0 && _tabHistory.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackFromTab();
      },
      child: Scaffold(
        backgroundColor: AppColors.creamBg,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: KeyedSubtree(
            key: ValueKey(_tabIndex),
            child: pages[_tabIndex],
          ),
        ),
        // Compact Sleek Pill Bottom Navigation Bar (3 tabs: Special, Plans, Profile)
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            height: 52,
            margin: const EdgeInsets.fromLTRB(44, 2, 44, 10),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.navyDeep.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                _navTab(0, Icons.restaurant_menu_rounded, Icons.restaurant_menu_outlined, 'Special'),
                _navTab(1, Icons.menu_book_rounded, Icons.menu_book_outlined, 'Plans'),
                _navTab(2, Icons.person_rounded, Icons.person_outline_rounded, 'Profile'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navTab(int idx, IconData activeIcon, IconData idleIcon, String tooltip) {
    final selected = _tabIndex == idx;
    return Expanded(
      child: InkWell(
        onTap: () => _switchTab(idx),
        borderRadius: BorderRadius.circular(999),
        child: Tooltip(
          message: tooltip,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? activeIcon : idleIcon,
                color: selected ? AppColors.royalBlue : AppColors.textSecondary.withValues(alpha: 0.65),
                size: selected ? 21 : 19.5,
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: selected ? 12 : 0,
                height: 2.5,
                decoration: BoxDecoration(
                  color: AppColors.royalBlue,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
