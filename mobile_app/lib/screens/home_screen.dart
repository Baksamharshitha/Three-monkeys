import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/kitchen_models.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_blue_header.dart';
import '../widgets/food_serving_animations.dart';
import 'meal_detail_screen.dart';
import 'my_plans_page.dart';
import 'notifications_page.dart';

class _OrbitDish {
  final String category;
  final String shortTabLabel;
  final IconData tabIcon;
  final String menuName;
  final String planTag;
  final String subtitle;
  final String imageAsset;
  final bool isNonVeg;

  const _OrbitDish({
    required this.category,
    required this.shortTabLabel,
    required this.tabIcon,
    required this.menuName,
    required this.planTag,
    required this.subtitle,
    required this.imageAsset,
    required this.isNonVeg,
  });
}

class HomeScreen extends StatefulWidget {
  final KitchenStore store;
  final VoidCallback onGoToPlans;
  final VoidCallback onGoToAddons;

  const HomeScreen({
    super.key,
    required this.store,
    required this.onGoToPlans,
    required this.onGoToAddons,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  static const List<_OrbitDish> _dishes = [
    _OrbitDish(
      category: 'veg',
      shortTabLabel: 'Veg Daily',
      tabIcon: Icons.eco_rounded,
      menuName: 'Pure Veg',
      planTag: 'PURE VEG • DAILY',
      subtitle: 'Traditional homestyle south Indian thali',
      imageAsset: 'assets/images/veg_thali.jpg',
      isNonVeg: false,
    ),
    _OrbitDish(
      category: 'gym_veg',
      shortTabLabel: 'Gym Veg',
      tabIcon: Icons.fitness_center_rounded,
      menuName: 'Gym Veg',
      planTag: 'GYM VEG • PRO',
      subtitle: '52g protein grilled paneer & quinoa',
      imageAsset: 'assets/images/gym_veg.jpg',
      isNonVeg: false,
    ),
    _OrbitDish(
      category: 'non_veg',
      shortTabLabel: 'Non-Veg',
      tabIcon: Icons.restaurant_rounded,
      menuName: 'Non-Veg Daily',
      planTag: 'NON-VEG • DAILY',
      subtitle: 'Chicken or Eggs traditional meal',
      imageAsset: 'assets/images/non_veg_thali.jpg',
      isNonVeg: true,
    ),
    _OrbitDish(
      category: 'gym_non_veg',
      shortTabLabel: 'Gym NV',
      tabIcon: Icons.bolt_rounded,
      menuName: 'Gym Non-Veg',
      planTag: 'GYM NON-VEG • PRO',
      subtitle: '55g+ lean grilled protein macro box',
      imageAsset: 'assets/images/gym_non_veg.jpg',
      isNonVeg: true,
    ),
  ];

  late double _orbitIndex;
  late double _animStartIndex;
  late double _animTargetIndex;
  late final AnimationController _spinCtrl;
  Curve _spinCurve = Curves.easeOutBack;
  int _lastHapticIdx = 0;

  @override
  void initState() {
    super.initState();
    final initial = _dishes.indexWhere((d) => d.category == widget.store.selectedCategory);
    _orbitIndex = (initial >= 0 ? initial : 0).toDouble();
    _animStartIndex = _orbitIndex;
    _animTargetIndex = _orbitIndex;
    _lastHapticIdx = _activeIdx;
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..addListener(() {
        final t = _spinCurve.transform(_spinCtrl.value);
        setState(() {
          _orbitIndex = _animStartIndex + (_animTargetIndex - _animStartIndex) * t;
        });
      });
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    super.dispose();
  }

  int get _activeIdx {
    final len = _dishes.length;
    return ((_orbitIndex.round() % len) + len) % len;
  }

  void _spinToIndex(double target, {Curve curve = Curves.easeOutBack, int durationMs = 520}) {
    _spinCurve = curve;
    _spinCtrl.duration = Duration(milliseconds: durationMs);
    _animStartIndex = _orbitIndex;
    _animTargetIndex = target;
    _spinCtrl.forward(from: 0);
  }

  void _onWheelDragStart(DragStartDetails details) {
    if (_spinCtrl.isAnimating) {
      _spinCtrl.stop();
    }
    _lastHapticIdx = _activeIdx;
  }

  void _onWheelDragUpdate(DragUpdateDetails details) {
    setState(() {
      _orbitIndex = _orbitIndex - details.delta.dy / 96.0;
    });
    final nextIdx = _activeIdx;
    if (nextIdx != _lastHapticIdx) {
      _lastHapticIdx = nextIdx;
      HapticFeedback.selectionClick();
      widget.store.setMealSelection(category: _dishes[nextIdx].category);
    }
  }

  void _onWheelDragEnd(DragEndDetails details) {
    final vy = details.primaryVelocity ?? 0.0;
    final momentumSteps = (-vy / 650.0).clamp(-2.0, 2.0);
    final snapped = (_orbitIndex + momentumSteps).roundToDouble();
    final len = _dishes.length;
    final targetIdx = ((snapped.toInt() % len) + len) % len;
    _spinToIndex(snapped, curve: Curves.easeOutCubic, durationMs: 420);
    widget.store.setMealSelection(category: _dishes[targetIdx].category);
  }

  void _selectDishByPlate(int dishIdx) {
    final currentMod = _activeIdx;
    var delta = dishIdx - currentMod;
    if (delta > _dishes.length / 2) delta -= _dishes.length;
    if (delta < -_dishes.length / 2) delta += _dishes.length;
    if (delta == 0) {
      _openDetail(context, _dishes[dishIdx].category);
      return;
    }
    _spinToIndex(_orbitIndex.roundToDouble() + delta);
    widget.store.setMealSelection(category: _dishes[dishIdx].category);
  }

  void _openDetail(BuildContext context, String category) {
    widget.store.setMealSelection(category: category);
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 560),
        reverseTransitionDuration: const Duration(milliseconds: 460),
        pageBuilder: (context, animation, secondaryAnimation) => MealDetailScreen(
          store: widget.store,
          category: category,
          onAddToPlan: widget.onGoToPlans,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final fade = CurvedAnimation(parent: animation, curve: Curves.easeOut);
          final pageScale = Tween<double>(begin: 0.92, end: 1.0).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          );
          return FadeTransition(
            opacity: fade,
            child: ScaleTransition(scale: pageScale, child: child),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final user = store.user;
    final currentActiveIdx = _activeIdx;
    final activeDish = _dishes[currentActiveIdx];
    final menuForDish = store.menus
            .where((m) => m.category == activeDish.category)
            .firstOrNull ??
        store.currentSelectedMenu;
    final activeSub = store.activeSubscription;

    return RefreshIndicator(
      color: AppColors.royalBlue,
      onRefresh: store.refreshAll,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Top Header: Logo + Greeting + Notification Bell
          Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              MediaQuery.of(context).padding.top + 10,
              18,
              0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Image.asset('assets/images/app_logo_icon.png', fit: BoxFit.contain),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hi, ${user?.name.split(' ').first ?? 'Guest'}!',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16.5,
                          color: AppColors.navyDeep,
                        ),
                      ),
                      const Text(
                        AppTheme.brandTagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.brightBlue,
                        ),
                      ),
                    ],
                  ),
                ),
                Stack(
                  children: [
                    GestureDetector(
                      onTap: () => _showNotificationsSheet(context),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          color: AppColors.navyDeep,
                        ),
                      ),
                    ),
                    if (store.unreadNotifCount > 0)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: AppColors.ctaOrange,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 5 Top Quick Cards: Veg Daily, Gym Veg, Non-Veg, Gym NV + Add-On
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                ...List.generate(_dishes.length, (i) {
                  final d = _dishes[i];
                  final selected = currentActiveIdx == i;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => _selectDishByPlate(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
                          decoration: BoxDecoration(
                            gradient: selected
                                ? const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [AppColors.royalBlue, AppColors.navyDeep],
                                  )
                                : null,
                            color: selected ? null : AppColors.white,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: selected ? AppColors.royalBlue : AppColors.border,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (selected ? AppColors.navyDeep : Colors.black)
                                    .withValues(alpha: selected ? 0.16 : 0.03),
                                blurRadius: selected ? 10 : 6,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                d.tabIcon,
                                size: 19,
                                color: selected ? AppColors.amber : AppColors.royalBlue,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                d.shortTabLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                                  color: selected ? Colors.white : AppColors.navyDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                Expanded(
                  child: GestureDetector(
                    onTap: widget.onGoToAddons,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
                      decoration: BoxDecoration(
                        color: AppColors.skyLight,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: AppColors.royalBlue.withValues(alpha: 0.35)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 6,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_circle_outline_rounded,
                            size: 19,
                            color: AppColors.royalBlue,
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Add-On',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.royalBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Half-Moon Orbital Wheel + Non-Overlapping Right Floating Spotlight Card
          SizedBox(
            height: 410,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                final cx = -w * 0.25;
                final cy = h * 0.50;
                final discRadius = w * 0.54;
                final orbitRadius = discRadius * 0.88;
                final centerPlateRight = cx + orbitRadius + 72.0;
                final cardWidth = min(184.0, max(148.0, w - (centerPlateRight + 16.0) - 14.0));

                final plateWidgets = <Widget>[];
                for (int i = 0; i < _dishes.length; i++) {
                  double diff = i - (_orbitIndex % _dishes.length);
                  while (diff > _dishes.length / 2) {
                    diff -= _dishes.length;
                  }
                  while (diff < -_dishes.length / 2) {
                    diff += _dishes.length;
                  }
                  final angle = diff * (pi / 3.2);
                  final isCenter = diff.abs() < 0.35;
                  final closeness = (1.0 - (diff.abs() / 1.5)).clamp(0.0, 1.0);
                  final plateSize = 76.0 + 68.0 * closeness;

                  final px = cx + orbitRadius * cos(angle);
                  final py = cy + orbitRadius * sin(angle);

                  final plateCircle = AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    width: plateSize,
                    height: plateSize,
                    padding: EdgeInsets.all(isCenter ? 5 : 3),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isCenter ? AppColors.amber : AppColors.border,
                        width: isCenter ? 2.8 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isCenter ? AppColors.amber : AppColors.navyDeep)
                              .withValues(alpha: isCenter ? 0.34 : 0.16),
                          blurRadius: isCenter ? 22 : 10,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Transform.scale(
                        scale: dishCircleFillScale(_dishes[i].imageAsset),
                        child: Image.asset(
                          _dishes[i].imageAsset,
                          fit: BoxFit.cover,
                          width: plateSize,
                          height: plateSize,
                        ),
                      ),
                    ),
                  );

                  plateWidgets.add(
                    Positioned(
                      left: px - plateSize / 2,
                      top: py - plateSize / 2,
                      child: GestureDetector(
                        onTap: () => _selectDishByPlate(i),
                        child: Stack(
                          alignment: Alignment.topCenter,
                          clipBehavior: Clip.none,
                          children: [
                            if (isCenter)
                              Hero(
                                tag: 'dish_hero_${_dishes[i].category}',
                                child: plateCircle,
                              )
                            else
                              plateCircle,
                            if (isCenter)
                              const Positioned(
                                top: -32,
                                child: RisingSteamOverlay(
                                  width: 100,
                                  height: 40,
                                  color: AppColors.brightBlue,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Unified Scrollable Wheel Layer (tightly bounded to Blue Half-Moon Disc + Orbiting Plates)
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: min(centerPlateRight + 16.0, w - cardWidth - 10.0),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragStart: _onWheelDragStart,
                        onVerticalDragUpdate: _onWheelDragUpdate,
                        onVerticalDragEnd: _onWheelDragEnd,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Left Royal Navy Half-Moon Disc with rotating luxury dial ring
                            Positioned(
                              left: cx - discRadius,
                              top: cy - discRadius,
                              child: Transform.rotate(
                                angle: -_orbitIndex * (pi / 3.2),
                                child: Container(
                                  width: discRadius * 2,
                                  height: discRadius * 2,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [AppColors.navyDeep, AppColors.royalBlue],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.navyDeep.withValues(alpha: 0.24),
                                        blurRadius: 24,
                                        offset: const Offset(8, 10),
                                      ),
                                    ],
                                  ),
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Container(
                                        width: discRadius * 1.45,
                                        height: discRadius * 1.45,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white.withValues(alpha: 0.10),
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                      ...List.generate(12, (tick) {
                                        final tickAngle = tick * (2 * pi / 12);
                                        final tickR = discRadius * 0.80;
                                        return Transform.translate(
                                          offset: Offset(
                                            tickR * cos(tickAngle),
                                            tickR * sin(tickAngle),
                                          ),
                                          child: Container(
                                            width: tick % 3 == 0 ? 6 : 3.5,
                                            height: tick % 3 == 0 ? 6 : 3.5,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Colors.white.withValues(
                                                alpha: tick % 3 == 0 ? 0.36 : 0.18,
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Orbiting Dish Plates
                            ...plateWidgets,
                          ],
                        ),
                      ),
                    ),

                    // Compact Narrow Floating White Spotlight Card leaving generous room for wheel & plate
                    Positioned(
                      right: 14,
                      top: 34,
                      width: cardWidth,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        child: Container(
                          key: ValueKey('card_${activeDish.category}'),
                          padding: const EdgeInsets.fromLTRB(13, 13, 13, 13),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: AppColors.border),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.navyDeep.withValues(alpha: 0.10),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 6.5,
                                    height: 6.5,
                                    decoration: BoxDecoration(
                                      color: activeDish.isNonVeg
                                          ? AppColors.nonVegRed
                                          : AppColors.vegGreen,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      activeDish.planTag,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.35,
                                        color: AppColors.royalBlue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                activeDish.menuName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.navyDeep,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                menuForDish?.title ?? activeDish.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.navyDeep,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                menuForDish?.chefNote ?? activeDish.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w400,
                                  color: AppColors.textSecondary,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                children: [
                                  _miniStatPill(
                                    Icons.fitness_center_rounded,
                                    '${menuForDish?.proteinG ?? 32}g Pro',
                                  ),
                                  _miniStatPill(
                                    Icons.local_fire_department_rounded,
                                    '${menuForDish?.calories ?? 580} kcal',
                                  ),
                                  _miniStatPill(
                                    Icons.schedule_rounded,
                                    '1:00 PM',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                height: 38,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.royalBlue,
                                    minimumSize: Size.zero,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  onPressed: () => _openDetail(context, activeDish.category),
                                  child: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'View Details',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w500,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        SizedBox(width: 5),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          color: AppColors.amber,
                                          size: 15,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Below the Wheel: ONLY show user's active plan card if they have one, else nothing
          if (activeSub != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
              child: PlatedEntrance(
                child: _ActiveHomePlanBanner(
                  sub: activeSub,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => MyPlansPage(
                          store: widget.store,
                          onGoToPlans: widget.onGoToPlans,
                        ),
                      ),
                    );
                  },
                ),
              ),
            )
          else
            const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _miniStatPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: AppColors.royalBlue),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: AppColors.navyDeep,
            ),
          ),
        ],
      ),
    );
  }

  void _showNotificationsSheet(BuildContext context) {
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 360),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, animation, secondaryAnimation) =>
            NotificationsPage(store: widget.store),
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          final fade = CurvedAnimation(parent: animation, curve: Curves.easeOut);
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.05),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
          return FadeTransition(
            opacity: fade,
            child: SlideTransition(position: slide, child: child),
          );
        },
      ),
    );
  }
}

class _ActiveHomePlanBanner extends StatelessWidget {
  final SubscriptionRecord sub;
  final VoidCallback onTap;

  const _ActiveHomePlanBanner({required this.sub, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.navyDeep, AppColors.royalBlue],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.amber.withValues(alpha: 0.4)),
          boxShadow: [
            BoxShadow(
              color: AppColors.navyDeep.withValues(alpha: 0.16),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.verified_rounded, color: AppColors.amber, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Active ${sub.planType.toUpperCase()} Plan • ${categoryLabel(sub.category)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${sub.startDate} → ${sub.effectiveEndDate} • 1:00 PM Lunch',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.amber),
          ],
        ),
      ),
    );
  }
}
