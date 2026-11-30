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

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        store: widget.store,
        onGoToPlans: () => setState(() => _tabIndex = 1),
        onGoToAddons: () => setState(() => _tabIndex = 2),
      ),
      SubscriptionScreen(store: widget.store),
      AddonsScreen(
        store: widget.store,
        onGoToPlans: () => setState(() => _tabIndex = 1),
      ),
      ProfileScreen(
        store: widget.store,
        onGoToPlans: () => setState(() => _tabIndex = 1),
      ),
    ];

    return Scaffold(
      body: SafeArea(child: pages[_tabIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        backgroundColor: AppColors.white,
        indicatorColor: AppColors.emeraldLight,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu, color: AppColors.emerald),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month, color: AppColors.emerald),
            label: 'Plans',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_bag_outlined),
            selectedIcon: Icon(Icons.shopping_bag, color: AppColors.emerald),
            label: 'Add-Ons',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppColors.emerald),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
