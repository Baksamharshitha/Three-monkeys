import 'package:flutter/material.dart';
import '../models/kitchen_models.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final user = store.user;
    final selectedCat = store.selectedCategory;
    final isNonVeg = selectedCat == 'non_veg' || selectedCat == 'gym_non_veg';
    final menu = store.currentSelectedMenu;
    final sub = store.activeSubscription;

    return RefreshIndicator(
      color: AppColors.emerald,
      onRefresh: store.refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        children: [
          // Pinterest-inspired Minimalist Header: Greeting + Tagline + Coral Notification Pill
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.warmCream,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(child: Text('🐒', style: TextStyle(fontSize: 22))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hi, ${user?.name.split(' ').first ?? 'Guest'}!',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const Text(
                      AppTheme.brandTagline,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.emerald,
                      ),
                    ),
                  ],
                ),
              ),
              Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.warmCream,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: IconButton(
                      onPressed: () => _showNotificationsSheet(context),
                      icon: const Icon(Icons.notifications_outlined, color: AppColors.textPrimary),
                    ),
                  ),
                  if (store.unreadNotifCount > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: AppColors.coral,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Warm Cream Delivery Pill Bar (matches Pinterest search/location pill)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.warmCream,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.location_on_rounded, size: 17, color: AppColors.emerald),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    user?.address ?? 'Set your delivery address',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: store.backendConnected ? AppColors.emerald : AppColors.coral,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    store.backendConnected ? 'LIVE' : 'SYNC',
                    style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 4 Rounded-Square Category Icon Tiles (Pinterest horizontal row aesthetic)
          const Text(
            'What would you like today?',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _CategoryIconTile(
                label: 'Vegetarian',
                emoji: '🥗',
                selected: selectedCat == 'veg',
                onTap: () => store.setMealSelection(category: 'veg'),
              ),
              _CategoryIconTile(
                label: 'Non-Veg',
                emoji: '🍗',
                selected: selectedCat == 'non_veg',
                onTap: () => store.setMealSelection(category: 'non_veg'),
              ),
              _CategoryIconTile(
                label: 'Gym Veg',
                emoji: '💪',
                selected: selectedCat == 'gym_veg',
                onTap: () => store.setMealSelection(category: 'gym_veg'),
              ),
              _CategoryIconTile(
                label: 'Gym Non-Veg',
                emoji: '🏋️',
                selected: selectedCat == 'gym_non_veg',
                onTap: () => store.setMealSelection(category: 'gym_non_veg'),
              ),
            ],
          ),

          // Non-Veg Protein Sub-Selector (Chicken, Fresh Fish, Eggs)
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: isNonVeg
                ? Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.warmCream,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        children: [
                          _NonVegPill(
                            label: 'Chicken',
                            emoji: '🍗',
                            selected: store.selectedNonVegType == 'chicken',
                            onTap: () => store.setMealSelection(nonVegType: 'chicken'),
                          ),
                          _NonVegPill(
                            label: 'Fresh Fish',
                            emoji: '🐟',
                            selected: store.selectedNonVegType == 'fish',
                            onTap: () => store.setMealSelection(nonVegType: 'fish'),
                          ),
                          _NonVegPill(
                            label: 'Eggs',
                            emoji: '🥚',
                            selected: store.selectedNonVegType == 'eggs',
                            onTap: () => store.setMealSelection(nonVegType: 'eggs'),
                          ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),

          const SizedBox(height: 22),

          // Today's Specials Header + Lunch/Dinner Switch
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Today's Specials",
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Fresh chef menu • Releases 8:00 AM',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.warmCream,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    _slotPill('Lunch', store.selectedSlot == 'lunch',
                        () => store.setMealSelection(slot: 'lunch')),
                    _slotPill('Dinner', store.selectedSlot == 'dinner',
                        () => store.setMealSelection(slot: 'dinner')),
                  ],
                ),
              ),
            ],
          ),

          // Overlapping Circular Dish Card (Pinterest signature layout!)
          if (menu != null) ...[
            const SizedBox(height: 54),
            _PinterestSpecialCard(
              menu: menu,
              onOpenDetails: () => _openDishDetailSheet(context, menu),
              onSubscribe: onGoToPlans,
            ),
          ] else ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.warmCream,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Column(
                children: [
                  Icon(Icons.schedule_rounded, size: 36, color: AppColors.emerald),
                  SizedBox(height: 8),
                  Text(
                    'Morning Menu Releases at 8:00 AM',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Chef is finishing tomorrow’s scheduled dishes. Check back at 8:00 AM!',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),

          // Floating Coral/Emerald Active Status or Subscribe Strip
          if (sub != null)
            _ActiveMealBanner(sub: sub, onManage: onGoToPlans, onAddons: onGoToAddons)
          else
            _CoralSubscribeStrip(onTap: onGoToPlans),
        ],
      ),
    );
  }

  Widget _slotPill(String text, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.emerald : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  void _openDishDetailSheet(BuildContext context, DailyMenu menu) {
    final imgPath = imageAssetForMenu(menu.category, menu.nonVegType);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.86,
        maxChildSize: 0.94,
        minChildSize: 0.6,
        builder: (_, ctrl) => Container(
          decoration: const BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListView(
            controller: ctrl,
            padding: EdgeInsets.zero,
            children: [
              // Matches middle screen of Pinterest pin: Emerald top curve + circular bowl
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 92),
                    decoration: const BoxDecoration(
                      color: AppColors.emerald,
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              onPressed: () => Navigator.pop(ctx),
                              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.coral,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${categoryLabel(menu.category)}${menu.nonVegType != 'none' ? ' • ${nonVegLabel(menu.nonVegType)}' : ''}',
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          menu.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: -64,
                    child: Container(
                      width: 148,
                      height: 148,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.16),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipOval(child: Image.asset(imgPath, fit: BoxFit.cover)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 78),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(menu.subtitle, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                    const SizedBox(height: 12),
                    Text(
                      '${menu.calories} kcal  •  ${menu.proteinG}g Protein  •  ${menu.carbsG}g Carbs  •  ${menu.fatG}g Fat',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.emerald),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.warmCream,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.coral,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(child: Text('🐒', style: TextStyle(fontSize: 20))),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Three Monkeys Kitchen',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                Text(AppTheme.brandTagline,
                                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                              ],
                            ),
                          ),
                          const Row(
                            children: [
                              Icon(Icons.star_rounded, color: AppColors.coral, size: 18),
                              SizedBox(width: 3),
                              Text('4.9', style: TextStyle(fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text('Included Inside Box',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 8),
                    ...menu.items.map(
                      (it) => Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_rounded, color: AppColors.emerald, size: 17),
                            const SizedBox(width: 8),
                            Expanded(child: Text(it, style: const TextStyle(fontSize: 13.5))),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.emerald,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          onGoToPlans();
                        },
                        child: const Text('Subscribe Daily / Weekly / Monthly',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotificationsSheet(BuildContext context) {
    store.markNotificationsRead();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.85,
        builder: (context, ctrl) => Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(4)),
            ),
            const Padding(
              padding: EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(Icons.notifications_active_outlined, color: AppColors.emerald),
                  SizedBox(width: 8),
                  Text('Kitchen Alerts & Menu Pushes',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                controller: ctrl,
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                itemCount: store.notifications.length,
                separatorBuilder: (context, i) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final n = store.notifications[i];
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warmCream,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.emerald,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                n.notifType.toUpperCase(),
                                style: const TextStyle(
                                    fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              n.createdAt.length >= 16 ? n.createdAt.substring(11, 16) : '',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(n.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(n.body, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                      ],
                    ),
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

class _CategoryIconTile extends StatelessWidget {
  final String label;
  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryIconTile({
    required this.label,
    required this.emoji,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: selected ? AppColors.emerald : AppColors.warmCream,
                borderRadius: BorderRadius.circular(18),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: AppColors.emerald.withValues(alpha: 0.25),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : [],
              ),
              child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 27)),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? AppColors.emerald : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NonVegPill extends StatelessWidget {
  final String label;
  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  const _NonVegPill({
    required this.label,
    required this.emoji,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.emerald : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 14)),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinterestSpecialCard extends StatelessWidget {
  final DailyMenu menu;
  final VoidCallback onOpenDetails;
  final VoidCallback onSubscribe;

  const _PinterestSpecialCard({
    required this.menu,
    required this.onOpenDetails,
    required this.onSubscribe,
  });

  @override
  Widget build(BuildContext context) {
    final imgPath = imageAssetForMenu(menu.category, menu.nonVegType);

    return GestureDetector(
      onTap: onOpenDetails,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 92, 18, 18),
            decoration: BoxDecoration(
              color: AppColors.warmCream,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.emerald,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${categoryLabel(menu.category)}${menu.nonVegType != 'none' ? ' • ${nonVegLabel(menu.nonVegType)}' : ''}',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${menu.calories} kcal • ${menu.proteinG}g Pro',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.emerald,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  menu.title,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.2),
                ),
                const SizedBox(height: 5),
                Text(
                  menu.subtitle,
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: menu.items
                      .take(4)
                      .map(
                        (item) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(item, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                          ),
                          onPressed: onSubscribe,
                          child: const Text('Subscribe Now',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: onOpenDetails,
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: const BoxDecoration(
                          color: AppColors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_forward_rounded, color: AppColors.emerald),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Overlapping Circular Dish Plate!
          Positioned(
            top: -48,
            child: Container(
              width: 134,
              height: 134,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(imgPath, fit: BoxFit.cover),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoralSubscribeStrip extends StatelessWidget {
  final VoidCallback onTap;
  const _CoralSubscribeStrip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: BoxDecoration(
          color: AppColors.coral,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: AppColors.coral.withValues(alpha: 0.3),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Row(
          children: [
            Icon(Icons.local_fire_department_rounded, color: Colors.white),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Daily • Weekly • Monthly Passes',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
            ),
            Text('View Plans →',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)),
          ],
        ),
      ),
    );
  }
}

class _ActiveMealBanner extends StatelessWidget {
  final SubscriptionRecord sub;
  final VoidCallback onManage;
  final VoidCallback onAddons;

  const _ActiveMealBanner({
    required this.sub,
    required this.onManage,
    required this.onAddons,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.emerald,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.coral,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${sub.planType.toUpperCase()} • ${categoryLabel(sub.category)}',
                  style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                ),
              ),
              const Spacer(),
              Text(
                'Ends ${sub.effectiveEndDate}',
                style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            sub.todayIsHeld
                ? 'Today’s meal is on Hold (Carried Forward)'
                : 'Today’s Kitchen Status: ${sub.todayKitchenStatus.replaceAll('_', ' ').toUpperCase()}',
            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '${sub.deliveredCount} meals taken • ${sub.remainingMeals} left • ${sub.heldCount} held',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: onManage,
                  child: const Text('Hold / Calendar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.white,
                    foregroundColor: AppColors.emerald,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: onAddons,
                  child: const Text('Add-Ons (<11 AM)',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
