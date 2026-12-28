import 'dart:math';
import 'package:flutter/material.dart';
import '../models/kitchen_models.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_blue_header.dart';
import '../widgets/food_serving_animations.dart';

class MealDetailScreen extends StatefulWidget {
  final KitchenStore store;
  final String category;
  final VoidCallback onAddToPlan;

  const MealDetailScreen({
    super.key,
    required this.store,
    required this.category,
    required this.onAddToPlan,
  });

  @override
  State<MealDetailScreen> createState() => _MealDetailScreenState();
}

class _MealDetailScreenState extends State<MealDetailScreen>
    with SingleTickerProviderStateMixin {
  late String _nonVegType;
  late final AnimationController _zoomCtrl;
  late final Animation<double> _zoomOutScale;
  bool _isPopping = false;

  @override
  void initState() {
    super.initState();
    _nonVegType = widget.store.selectedNonVegType;
    if (_nonVegType == 'none') _nonVegType = 'chicken';
    _zoomCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      value: 1.0,
    );
    // Holds at 1.0 after Hero zoom-out settle; reverses 1.0 -> 1.24 for crisp zoom-in on Back navigation.
    _zoomOutScale = Tween<double>(begin: 1.24, end: 1.0).animate(
      CurvedAnimation(parent: _zoomCtrl, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _zoomCtrl.dispose();
    super.dispose();
  }

  bool get _isNonVegCategory =>
      widget.category == 'non_veg' || widget.category == 'gym_non_veg';

  bool get _isGymCategory =>
      widget.category == 'gym_veg' || widget.category == 'gym_non_veg';

  DailyMenu _resolveMenu() {
    final nvKey = _isNonVegCategory ? _nonVegType : 'none';
    final match = widget.store.menus.where(
      (m) => m.category == widget.category && m.nonVegType == nvKey,
    );
    if (match.isNotEmpty) return match.first;

    final catMatch = widget.store.menus.where((m) => m.category == widget.category);
    if (catMatch.isNotEmpty) return catMatch.first;

    return DailyMenu(
      id: 0,
      menuDate: '',
      category: widget.category,
      nonVegType: nvKey,
      mealSlot: 'lunch',
      title: categoryLabel(widget.category),
      subtitle: 'A wholesome, traditional meal prepared fresh every morning.',
      items: ['Steamed Rice', 'Signature Curry', 'Poriyal', 'Curd'],
      calories: 590,
      proteinG: 28,
      carbsG: 62,
      fatG: 16,
      chefNote: 'Freshly prepared with cold-pressed oils & traditional spices.',
    );
  }

  Future<void> _handleBackWithZoomIn() async {
    if (_isPopping) return;
    _isPopping = true;
    try {
      await _zoomCtrl.reverse();
    } catch (_) {}
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final menu = _resolveMenu();
    final imgPath = imageAssetForMenu(widget.category, menu.nonVegType);
    final singleMealPrice =
        widget.store.pricingMatrix[widget.category]?['daily']?.toInt() ?? 149;

    final half = (menu.items.length / 2).ceil();
    final leftItems = menu.items.take(half).toList();
    final rightItems = menu.items.skip(half).toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackWithZoomIn();
      },
      child: Scaffold(
        backgroundColor: AppColors.creamBg,
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // Curved Royal Blue Top Header (shows category pill at top, NO wishlist heart icon)
                    CurvedBlueHeader(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
                      curveDepthFactor: 0.74,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: _handleBackWithZoomIn,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${categoryLabel(widget.category)} • ${_isGymCategory ? 'Gym Meal' : 'Daily Meal'}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 40),
                        ],
                      ),
                    ),

                    const SizedBox(height: 6),

                    // Realistic Full-Bleed Circular Dish Plate (zoom-out on Home -> Detail, zoom-in on Back)
                    Stack(
                      alignment: Alignment.topCenter,
                      clipBehavior: Clip.none,
                      children: [
                        const Positioned(
                          top: -28,
                          child: RisingSteamOverlay(
                            width: 140,
                            height: 50,
                            color: AppColors.brightBlue,
                          ),
                        ),
                        Hero(
                          tag: 'dish_hero_${widget.category}',
                          flightShuttleBuilder: (
                            flightContext,
                            animation,
                            flightDirection,
                            fromHeroContext,
                            toHeroContext,
                          ) {
                            final toHero = toHeroContext.widget as Hero;
                            final scaleAnim = flightDirection == HeroFlightDirection.push
                                ? TweenSequence<double>([
                                    TweenSequenceItem(
                                      tween: Tween(begin: 1.0, end: 1.28)
                                          .chain(CurveTween(curve: Curves.easeOut)),
                                      weight: 38,
                                    ),
                                    TweenSequenceItem(
                                      tween: Tween(begin: 1.28, end: 1.0)
                                          .chain(CurveTween(curve: Curves.easeOutCubic)),
                                      weight: 62,
                                    ),
                                  ]).animate(animation)
                                : Tween<double>(begin: 1.0, end: 1.20).animate(
                                    CurvedAnimation(
                                      parent: animation,
                                      curve: Curves.easeInOutCubic,
                                    ),
                                  );
                            return ScaleTransition(
                              scale: scaleAnim,
                              child: toHero.child,
                            );
                          },
                          child: ScaleTransition(
                            scale: _zoomOutScale,
                            child: Container(
                              width: 218,
                              height: 218,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.navyDeep.withValues(alpha: 0.24),
                                    blurRadius: 28,
                                    spreadRadius: 1,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 360),
                                transitionBuilder: (child, anim) => ScaleTransition(
                                  scale: Tween(begin: 1.12, end: 1.0).animate(anim),
                                  child: FadeTransition(opacity: anim, child: child),
                                ),
                                child: ClipOval(
                                  key: ValueKey(imgPath),
                                  child: Transform.scale(
                                    scale: dishCircleFillScale(imgPath),
                                    child: Image.asset(
                                      imgPath,
                                      fit: BoxFit.cover,
                                      width: 218,
                                      height: 218,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                      child: Column(
                        children: [
                          // Normal Font Dish Name (duplicate category badge below image removed)
                          Text(
                            menu.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                              color: AppColors.navyDeep,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            menu.subtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                              color: AppColors.textSecondary,
                              height: 1.45,
                            ),
                          ),

                          if (_isNonVegCategory) ...[
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                _proteinChip('chicken', '🍗 Chicken'),
                                _proteinChip('fish', '🐟 Fresh Fish'),
                                _proteinChip('eggs', '🥚 Eggs'),
                              ],
                            ),
                          ],

                          const SizedBox(height: 18),

                          // Nutrition Highlights
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                _highlightItem(
                                  Icons.fitness_center_rounded,
                                  '${menu.proteinG}g Protein',
                                  'High Nutrition',
                                ),
                                _verticalDivider(),
                                _highlightItem(
                                  Icons.local_fire_department_rounded,
                                  '${menu.calories} kcal',
                                  'Balanced Energy',
                                ),
                                _verticalDivider(),
                                _highlightItem(
                                  Icons.spa_outlined,
                                  '${menu.carbsG}g Carbs',
                                  'Light on Stomach',
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Lunch Delivery 1:00 PM Strip
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            decoration: BoxDecoration(
                              color: AppColors.skyLight,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.schedule_rounded, size: 17, color: AppColors.royalBlue),
                                SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Your meal will come to your plate at 1:00 PM',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                      color: AppColors.royalBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // About This Dish
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'About This Dish',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                    color: AppColors.navyDeep,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  menu.chefNote.isNotEmpty
                                      ? menu.chefNote
                                      : 'Crafted fresh every morning using heritage recipes, cold-pressed oils, and zero preservatives.',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w400,
                                    height: 1.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Meal Includes as 2 Vertical Text Columns (NO item images!)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Meal Includes',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                    color: AppColors.navyDeep,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: leftItems.map((it) => _includeBullet(it)).toList(),
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      height: max(36.0, leftItems.length * 30.0),
                                      margin: const EdgeInsets.symmetric(horizontal: 10),
                                      color: AppColors.border,
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: rightItems.map((it) => _includeBullet(it)).toList(),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Sticky Normal-Font Checkout Footer
            Container(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: const BoxDecoration(
                color: AppColors.white,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '₹$singleMealPrice ',
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w600,
                                color: AppColors.navyDeep,
                              ),
                            ),
                            const TextSpan(
                              text: '/ Meal',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Text(
                        'Delivered hot at 1:00 PM',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.royalBlue,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () {
                          widget.store.setMealSelection(
                            category: widget.category,
                            nonVegType: _isNonVegCategory ? _nonVegType : 'none',
                          );
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          }
                          widget.onAddToPlan();
                        },
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Add to Plan',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.arrow_forward_rounded, size: 17),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _includeBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_circle_outline_rounded, size: 15, color: AppColors.royalBlue),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: AppColors.textPrimary,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _proteinChip(String key, String label) {
    final selected = _nonVegType == key;
    return GestureDetector(
      onTap: () => setState(() => _nonVegType = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.royalBlue : AppColors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.royalBlue : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 12.5,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _highlightItem(IconData icon, String title, String subtitle) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: AppColors.skyLight,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17, color: AppColors.royalBlue),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
              color: AppColors.navyDeep,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(width: 1, height: 48, color: AppColors.border);
  }
}
