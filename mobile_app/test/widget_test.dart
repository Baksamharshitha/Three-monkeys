import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:three_monkeys/main.dart';
import 'package:three_monkeys/models/kitchen_models.dart';
import 'package:three_monkeys/screens/addons_screen.dart';
import 'package:three_monkeys/screens/home_screen.dart';
import 'package:three_monkeys/screens/profile_screen.dart';
import 'package:three_monkeys/screens/subscription_screen.dart';
import 'package:three_monkeys/services/kitchen_store.dart';
import 'package:three_monkeys/theme/app_theme.dart';

void main() {
  testWidgets('Auth screen matches welcome hero and opens Get Started or Sign In sheets', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);

    await tester.pumpWidget(ThreeMonkeysApp(store: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('The Bachelor\nFlavours'), findsNothing);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Create Your Account'), findsOneWidget);
    expect(find.text('Verify OTP & Register'), findsOneWidget);
  });

  testWidgets('Sign In with unregistered mobile redirects user to Register with message', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);

    await tester.pumpWidget(ThreeMonkeysApp(store: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    await tester.tap(find.text('Sign In'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Welcome Back'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '9998887776');
    await tester.ensureVisible(find.text('Request OTP'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Request OTP'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('not registered yet'), findsOneWidget);
    expect(find.text('Create Your Account'), findsOneWidget);
    expect(find.text('Verify OTP & Register'), findsOneWidget);
  });

  testWidgets('Home shows orbital wheel without banners when no active plan and shows active plan when subscribed',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Harshi',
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

    expect(find.text("Today's\nSpecial"), findsNothing);
    expect(find.text('Veg Daily'), findsOneWidget);
    expect(find.text('Gym Veg'), findsOneWidget);
    expect(find.text('Non-Veg'), findsOneWidget);
    expect(find.text('Gym NV'), findsOneWidget);
    expect(find.text('Add-On'), findsOneWidget);
    expect(find.text('Pure Veg'), findsOneWidget);
    expect(find.text('View Details'), findsOneWidget);
    // Home top header shows The Bachelor Flavours tagline
    expect(find.text(AppTheme.brandTagline), findsOneWidget);
    final dishRect = tester.getRect(find.byType(Hero).first);
    final cardBtnRect = tester.getRect(find.text('View Details'));
    expect(dishRect.right < cardBtnRect.left, isTrue);
    // Banners below wheel are removed
    expect(find.text('Eat Healthy, Live Happy'), findsNothing);
    expect(find.text('Special Plans'), findsNothing);

    // Dragging vertically right over the center food plate spins the wheel to next dish
    await tester.drag(find.byType(Hero).first, const Offset(0, -110));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(find.text('Gym Veg'), findsAtLeastNWidgets(1));
    await tester.drag(find.byType(Hero).first, const Offset(0, 110));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(find.text('Pure Veg'), findsOneWidget);

    // Subscribe user -> Active plan banner renders cleanly below the wheel
    store.activeSubscription = SubscriptionRecord(
      id: 1,
      userId: 1,
      planType: 'weekly',
      category: 'veg',
      nonVegType: 'none',
      mealSlot: 'lunch',
      startDate: '2026-12-07',
      durationDays: 7,
      baseEndDate: '2026-12-13',
      effectiveEndDate: '2026-12-13',
      amountPaid: 949,
      paymentMethod: 'UPI',
      paymentRef: 'TM-UPI-123456',
      status: 'active',
      todayKitchenStatus: 'preparing',
      heldDates: const [],
      heldCount: 0,
      deliveredCount: 1,
      remainingMeals: 6,
      todayIsHeld: false,
      calendarDays: const [],
    );
    store.notifyListeners();
    await tester.pump();
    await tester.dragFrom(const Offset(750, 480), const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Active WEEKLY Plan'), findsOneWidget);

    // Scroll back up and open Meal Detail via side View Details button
    await tester.dragFrom(const Offset(750, 200), const Offset(0, 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('View Details'));
    for (int k = 0; k < 5; k++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.text('Pure Veg • Daily Meal'), findsOneWidget);
    expect(find.text('Your meal will come to your plate at 1:00 PM'), findsOneWidget);
    expect(find.text('Meal Includes'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border_rounded), findsNothing);
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);
    expect(find.text('Add to Plan'), findsOneWidget);
  });

  testWidgets('MainShell moves Add-On from bottom nav to top bar and keeps 3 bottom tabs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Harshi',
      phone: '+919876543210',
      address: '100ft Rd, Indiranagar',
    );

    await tester.pumpWidget(ThreeMonkeysApp(store: store));
    await tester.pump();

    expect(find.byIcon(Icons.shopping_cart_outlined), findsNothing);
    expect(find.byIcon(Icons.shopping_cart_rounded), findsNothing);
    // Bottom nav has 3 tabs (Special, Plans, Profile) — Add-On is in Home top header
    expect(find.byType(Tooltip), findsNWidgets(3));
    expect(find.text('Add-On'), findsOneWidget);

    await tester.tap(find.text('Add-On'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Kitchen Add-Ons'), findsOneWidget);
  });

  testWidgets('Add-ons are locked when user has no active subscription', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Harshi',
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

  testWidgets('Profile shows shaded blue customer-only clear pattern without admin console', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Harshi',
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
    expect(find.text('Hold Meal'), findsOneWidget);
    expect(find.text('Before 8:00 AM'), findsOneWidget);
    expect(find.text('Kitchen Admin Console'), findsNothing);

    await tester.scrollUntilVisible(find.text('Delete Account'), 200);
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Help & Support'), findsOneWidget);
    expect(find.text('About Three Monkeys'), findsOneWidget);
    expect(find.text('Delete Account'), findsOneWidget);
  });

  testWidgets('Plans screen hides Royal Tiffin Membership and starts with no plan pre-selected', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: Scaffold(body: SubscriptionScreen(store: store)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('ROYAL TIFFIN MEMBERSHIP'), findsNothing);
    expect(find.text('Select a Plan Above'), findsOneWidget);
  });

  testWidgets('Swiping notification left or right deletes it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Harshi',
      phone: '+919876543210',
      address: '100ft Rd, Indiranagar',
    );
    store.notifications = [
      KitchenNotification(
        id: 101,
        title: 'Out for Delivery',
        body: 'Your lunch box is on the way!',
        notifType: 'delivery',
        category: 'all',
        createdAt: '2026-12-07 12:30:00',
      ),
      KitchenNotification(
        id: 102,
        title: 'Chef Update',
        body: 'Fresh sambar prepared today',
        notifType: 'menu_push',
        category: 'all',
        createdAt: '2026-12-07 08:05:00',
      ),
    ];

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

    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Out for Delivery'), findsOneWidget);
    expect(find.text('Chef Update'), findsOneWidget);

    await tester.ensureVisible(find.text('Out for Delivery'));
    await tester.fling(find.byKey(const ValueKey('notif_101')), const Offset(700, 0), 1200);
    for (int k = 0; k < 5; k++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Out for Delivery'), findsNothing);
    expect(store.notifications.length, 1);

    await tester.ensureVisible(find.text('Chef Update'));
    await tester.fling(find.byKey(const ValueKey('notif_102')), const Offset(-700, 0), 1200);
    for (int k = 0; k < 5; k++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Chef Update'), findsNothing);
    expect(store.notifications, isEmpty);
    expect(find.text('No notifications right now'), findsOneWidget);
  });

  testWidgets('Madhapur 6km delivery zone math & OpenStreetMap picker trigger in Register and Profile',
      (tester) async {
    expect(KitchenStore.kitchenAddress, contains('C9XQ+M89'));
    expect(KitchenStore.deliveryRadiusKm, 6.0);
    expect(KitchenStore.isWithinDeliveryZone(17.4480, 78.3910), isTrue);
    expect(KitchenStore.isWithinDeliveryZone(17.3616, 78.4747), isFalse);
    final farDist = KitchenStore.distanceKmFromKitchen(17.3616, 78.4747);
    expect(KitchenStore.comingSoonMessage(farDist).toLowerCase(), contains('coming soon to your place'));

    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);

    await tester.pumpWidget(ThreeMonkeysApp(store: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    await tester.tap(find.text('Get Started'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Pick Address on Map (6 km Madhapur)'), findsOneWidget);
  });

  testWidgets('Profile navigates to separate My Plans and Address Book pages without duplicate zone card',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Harshi',
      phone: '+919876543210',
      address: 'VIP Hills, Madhapur, Hyderabad',
      latitude: 17.4540,
      longitude: 78.3880,
      distanceKm: 0.04,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: Scaffold(body: ProfileScreen(store: store)),
      ),
    );
    await tester.pump();

    // Delivery Location & Zone must not be repeated on the main Profile screen
    expect(find.text('Delivery Location & Zone'), findsNothing);

    // Tapping My Plans opens full MyPlansPage without header back arrow; system back returns
    await tester.scrollUntilVisible(find.text('My Plans'), 250);
    await tester.ensureVisible(find.text('My Plans'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Plans'));
    await tester.pumpAndSettle();
    expect(find.text('Active plans & all taken meal plans'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Tapping Address Book opens full AddressBookPage with Delivery Location & Zone inside
    await tester.scrollUntilVisible(find.text('Address Book'), 250);
    await tester.ensureVisible(find.text('Address Book'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Address Book'));
    await tester.pumpAndSettle();
    expect(find.text('Saved addresses & delivery zone'), findsOneWidget);
    expect(find.text('Delivery Location & Zone'), findsOneWidget);
    expect(find.text('Add New Address (Map)'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);
  });

  testWidgets('Subscription screen blocks Today after 10AM for Daily, Weekly, and Monthly plans',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);

    await store.adminToggleDemoClock(true, time: '13:30');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: Scaffold(body: SubscriptionScreen(store: store)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    for (final planLabel in ['Daily Trial', 'Weekly Flex', 'Monthly Pro']) {
      await tester.ensureVisible(find.text(planLabel));
      await tester.pump();
      await tester.tap(find.text(planLabel));
      await tester.pump();
      expect(find.text('Today Closed'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);
    }

    // Remove fish check: switching to Non-Veg shows Chicken and Eggs only
    await tester.ensureVisible(find.text('Non-Veg'));
    await tester.pump();
    await tester.tap(find.text('Non-Veg'));
    await tester.pump();
    expect(find.text('🍗 Chicken'), findsOneWidget);
    expect(find.text('🥚 Eggs'), findsOneWidget);
    expect(find.text('🐟 Fresh Fish'), findsNothing);
  });

  testWidgets('Home active plan banner navigates to My Plans and no back arrow icon renders', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = KitchenStore();
    await store.initialize(startTimers: false);
    addTearDown(store.dispose);
    store.user = UserProfile(
      id: 1,
      name: 'Harshi',
      phone: '+919876543210',
      address: 'VIP Hills, Madhapur, Hyderabad',
      latitude: 17.4540,
      longitude: 78.3880,
      distanceKm: 0.04,
    );
    store.activeSubscription = SubscriptionRecord(
      id: 1,
      userId: 1,
      planType: 'weekly',
      category: 'veg',
      nonVegType: 'none',
      mealSlot: 'lunch',
      startDate: '2099-01-01',
      durationDays: 7,
      baseEndDate: '2099-01-07',
      effectiveEndDate: '2099-01-07',
      amountPaid: 949,
      paymentMethod: 'UPI',
      paymentRef: 'TM-UPI-123456',
      status: 'active',
      todayKitchenStatus: 'preparing',
      heldDates: const [],
      heldCount: 0,
      deliveredCount: 1,
      remainingMeals: 6,
      todayIsHeld: false,
      calendarDays: const [],
    );
    store.subscriptionHistory = [store.activeSubscription!];

    await tester.pumpWidget(ThreeMonkeysApp(store: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);
    await tester.dragFrom(const Offset(720, 450), const Offset(0, -320));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.textContaining('Active WEEKLY Plan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Active plans & all taken meal plans'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Switch to Plans tab and verify no back arrow icon renders and system back returns to Home
    await tester.tap(find.byTooltip('Plans'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Curated Meal Plans'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('View Details'), findsOneWidget);
  });
}
