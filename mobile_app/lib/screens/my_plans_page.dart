import 'package:flutter/material.dart';

import '../models/kitchen_models.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_blue_header.dart';

class MyPlansPage extends StatefulWidget {
  final KitchenStore store;
  final VoidCallback? onGoToPlans;

  const MyPlansPage({
    super.key,
    required this.store,
    this.onGoToPlans,
  });

  @override
  State<MyPlansPage> createState() => _MyPlansPageState();
}

class _MyPlansPageState extends State<MyPlansPage> {
  KitchenStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.fetchActiveSubscription();
  }

  String _planTierTitle(String type) {
    if (type == 'daily') return 'Daily Trial (1 Day)';
    if (type == 'monthly') return 'Monthly Pro (30 Days)';
    return 'Weekly Flex (7 Days)';
  }

  Widget _buildPlanCard(SubscriptionRecord p, {required bool isActive}) {
    final catTxt = categoryLabel(p.category) +
        (p.nonVegType != 'none' ? ' • ${nonVegLabel(p.nonVegType)}' : '');
    final menuTitle = (p.menuTitle != null && p.menuTitle!.trim().isNotEmpty)
        ? p.menuTitle!
        : '$catTxt Signature Box';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFFF3F7FF) : AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive ? AppColors.royalBlue : AppColors.border,
          width: isActive ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyDeep.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_planTierTitle(p.planType)} • $catTxt',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navyDeep,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isActive ? AppColors.royalBlue : const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isActive ? 'ACTIVE' : 'TAKEN • ${p.status.toUpperCase()}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isActive ? AppColors.white : AppColors.navyDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            menuTitle,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          if (p.menuItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: p.menuItems
                  .take(4)
                  .map(
                    (it) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.skyLight,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        it,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.navyDeep,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.creamBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                Text(
                  '📅 ${p.startDate} → ${p.effectiveEndDate}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.navyDeep,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '💳 ₹${p.amountPaid.round()} (${p.paymentMethod})',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.navyDeep,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  isActive
                      ? '🍽️ ${p.remainingMeals} remaining${p.heldCount > 0 ? ' • ${p.heldCount} held' : ''}'
                      : '🍽️ ${p.deliveredCount} delivered${p.heldCount > 0 ? ' • ${p.heldCount} held' : ''}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBg,
      body: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final plans = <SubscriptionRecord>[...store.subscriptionHistory];
          if (plans.isEmpty && store.activeSubscription != null) {
            plans.add(store.activeSubscription!);
          }
          final activePlans = plans.where((p) => p.status == 'active').toList();
          final takenPlans = plans.where((p) => p.status != 'active').toList();

          return Column(
            children: [
              CurvedBlueHeader(
                padding: const EdgeInsets.fromLTRB(14, 12, 18, 30),
                curveDepthFactor: 0.78,
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: AppColors.white,
                        size: 20,
                      ),
                    ),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'My Plans',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Active plans & all taken meal plans',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFFD6E5FB),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        '${plans.length} Total',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFFDE68A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: plans.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: AppColors.skyLight,
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: const Icon(
                                  Icons.restaurant_menu_rounded,
                                  size: 36,
                                  color: AppColors.royalBlue,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'No Meal Plans Taken Yet',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navyDeep,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Subscribe to Daily Trial, Weekly Flex, or Monthly Pro for freshly cooked 1:00 PM tiffin delivery.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: AppColors.textSecondary,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                        children: [
                          if (activePlans.isNotEmpty) ...[
                            const Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: Text(
                                'ACTIVE PLANS',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: AppColors.royalBlue,
                                ),
                              ),
                            ),
                            ...activePlans.map((p) => _buildPlanCard(p, isActive: true)),
                          ],
                          if (takenPlans.isNotEmpty) ...[
                            Padding(
                              padding: EdgeInsets.only(
                                top: activePlans.isNotEmpty ? 8 : 0,
                                bottom: 8,
                              ),
                              child: const Text(
                                'TAKEN / PAST PLANS',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            ...takenPlans.map((p) => _buildPlanCard(p, isActive: false)),
                          ],
                        ],
                      ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.royalBlue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onGoToPlans?.call();
                      },
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: Text(
                        activePlans.isEmpty
                            ? 'Choose a Meal Plan'
                            : 'Browse or Switch Plan',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
