import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:three_monkeys/main.dart';
import 'package:three_monkeys/models/kitchen_models.dart';
import 'package:three_monkeys/screens/addons_screen.dart';
import 'package:three_monkeys/screens/home_screen.dart';
import 'package:three_monkeys/screens/profile_screen.dart';
import 'package:three_monkeys/services/kitchen_store.dart';
import 'package:three_monkeys/theme/app_theme.dart';

void main() {
  testWidgets('Auth screen displays tagline, Name, Phone, Address and OTP action', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);

    await tester.pumpWidget(ThreeMonkeysApp(store: store));
    await tester.pump();

    expect(find.text('Ancient recipes in modern hands'), findsOneWidget);
    expect(find.text('Send OTP Verification'), findsOneWidget);
    expect(find.text('Full Name'), findsOneWidget);
    expect(find.text('Delivery Address'), findsOneWidget);
  });

  testWidgets('Home shows 4 meal types and Non-Veg reveals Chicken, Fresh Fish, Eggs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Test User',
      phone: '+919876543210',
      address: '100ft Rd, Indiranagar',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: Scaffold(
          body: AnimatedBuilder(
            animation: store,
            builder: (context, _) => HomeScreen(
              store: store,
              onGoToPlans: () {},
              onGoToAddons: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Vegetarian'), findsOneWidget);
    expect(find.text('Non-Veg'), findsOneWidget);
    expect(find.text('Gym Veg'), findsOneWidget);
    expect(find.text('Gym Non-Veg'), findsOneWidget);
    expect(find.text('Ancient recipes in modern hands'), findsOneWidget);

    await tester.ensureVisible(find.text('Non-Veg'));
    await tester.tap(find.text('Non-Veg'));
    await tester.pumpAndSettle();

    expect(find.text('Chicken'), findsOneWidget);
    expect(find.text('Fresh Fish'), findsOneWidget);
    expect(find.text('Eggs'), findsOneWidget);
  });

  testWidgets('Add-ons are locked when user has no active subscription', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Test User',
      phone: '+919876543210',
      address: '100ft Rd, Indiranagar',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: Scaffold(
          body: AddonsScreen(store: store, onGoToPlans: () {}),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Subscribers-Only Kitchen Add-Ons'), findsOneWidget);
    expect(find.text('Choose a Subscription Plan'), findsOneWidget);
  });

  testWidgets('Profile shows customer-only clear pattern without admin console', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Rohan',
      phone: '+919876543210',
      address: '100ft Rd, Indiranagar',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: Scaffold(
          body: ProfileScreen(store: store),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Meals Taken'), findsOneWidget);
    expect(find.text('Held Meals'), findsOneWidget);
    expect(find.text('Kitchen Admin Console'), findsNothing);
    expect(find.text('Send OTP Verification'), findsNothing);

    await tester.scrollUntilVisible(find.text('Delete Account'), 200);
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Help & Support'), findsOneWidget);
    expect(find.text('About Three Monkeys'), findsOneWidget);
    expect(find.text('Delete Account'), findsOneWidget);
  });
}
