import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/kitchen_models.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';

class SubscriptionScreen extends StatefulWidget {
  final KitchenStore store;
  const SubscriptionScreen({super.key, required this.store});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  String _planType = 'weekly'; // daily, weekly, monthly
  String _mealSlot = 'lunch'; // lunch, dinner, both
  late String _category;
  late String _nonVegType;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _category = widget.store.selectedCategory;
    _nonVegType = widget.store.selectedNonVegType;
  }

  Future<void> _openPaymentSheet() async {
    final price = widget.store.computePlanPrice(_planType, _category, _mealSlot);
    String method = 'UPI';

    final confirmed = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Confirm & Pay Subscription',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                '${_planType.toUpperCase()} • ${categoryLabel(_category)}${(_category == 'non_veg' || _category == 'gym_non_veg') ? ' (${nonVegLabel(_nonVegType)})' : ''} • ${_mealSlot.toUpperCase()}',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.creamBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Payable', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      '₹${price.toInt()}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ember,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('Payment Method', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 8),
              ...['UPI', 'Card', 'Wallet'].map(
                (m) => RadioListTile<String>(
                  value: m,
                  groupValue: method,
                  activeColor: AppColors.ember,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    m == 'UPI'
                        ? 'UPI (GPay / PhonePe / Paytm)'
                        : (m == 'Card' ? 'Credit / Debit Card' : 'Three Monkeys Wallet'),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  onChanged: (v) => setModalState(() => method = v ?? 'UPI'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ember,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () => Navigator.pop(ctx, method),
                  child: Text('Pay ₹${price.toInt()} & Activate Plan',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == null) return;
    setState(() => _submitting = true);
    try {
      await widget.store.subscribe(
        planType: _planType,
        category: _category,
        nonVegType: _nonVegType,
        mealSlot: _mealSlot,
        startDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
        paymentMethod: confirmed,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Subscription activated! Add-ons unlocked before 11:00 AM.'),
            backgroundColor: AppColors.vegGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.nonVegRed),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _onTapCalendarDay(SubscriptionRecord sub, CalendarDay day) async {
    if (sub.planType == 'daily') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Day holds & carry-forward are only available on Weekly and Monthly plans.'),
        ),
      );
      return;
    }
    if (!day.canToggleHold) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Past or already delivered days cannot be modified.')),
      );
      return;
    }

    final actionLabel = day.isHeld ? 'Resume Meal' : 'Hold Day & Carry Forward';
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(actionLabel),
        content: Text(
          day.isHeld
              ? 'Resume your ${sub.mealSlot} box on ${day.date}? Your carried-forward extension day will adjust automatically.'
              : 'Stop your ${sub.mealSlot} delivery on ${day.date}? This meal credit will automatically carry forward and extend your subscription end date by +1 day.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.ember),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(day.isHeld ? 'Resume' : 'Hold & Carry Forward'),
          ),
        ],
      ),
    );

    if (proceed != true) return;
    try {
      final msg = await widget.store.toggleHoldDay(day);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.charcoal),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppColors.nonVegRed),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = widget.store.activeSubscription;
    final price = widget.store.computePlanPrice(_planType, _category, _mealSlot);
    final isNv = _category == 'non_veg' || _category == 'gym_non_veg';

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
      children: [
        const Text(
          'Meal Subscriptions',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'Daily, Weekly & Monthly plans with flexible day holds & automatic carry-forward.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 18),

        if (sub != null) ...[
          _buildActiveCalendarCard(sub),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 14),
          const Text(
            'Switch or Start a New Plan',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
        ],

        // Plan Cards: Daily, Weekly, Monthly
        _PlanOptionCard(
          title: 'Daily Trial',
          subtitle: '1 Day • Fresh cooked meal box',
          badge: '1 Day',
          price: widget.store.computePlanPrice('daily', _category, _mealSlot),
          selected: _planType == 'daily',
          onTap: () => setState(() => _planType = 'daily'),
        ),
        const SizedBox(height: 10),
        _PlanOptionCard(
          title: 'Weekly Flex',
          subtitle: '7 Days • Hold & carry forward any missed lunch/day',
          badge: 'Popular',
          price: widget.store.computePlanPrice('weekly', _category, _mealSlot),
          selected: _planType == 'weekly',
          onTap: () => setState(() => _planType = 'weekly'),
        ),
        const SizedBox(height: 10),
        _PlanOptionCard(
          title: 'Monthly Pro',
          subtitle: '30 Days • Unlimited day holds + best per-meal rate',
          badge: 'Best Value',
          price: widget.store.computePlanPrice('monthly', _category, _mealSlot),
          selected: _planType == 'monthly',
          onTap: () => setState(() => _planType = 'monthly'),
        ),

        const SizedBox(height: 18),
        const Text('Food Category', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['veg', 'non_veg', 'gym_veg', 'gym_non_veg'].map((c) {
            final sel = _category == c;
            return ChoiceChip(
              label: Text(categoryLabel(c)),
              selected: sel,
              selectedColor: categoryColor(c).withOpacity(0.18),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w700,
                color: sel ? categoryColor(c) : AppColors.textPrimary,
              ),
              onSelected: (_) => setState(() => _category = c),
            );
          }).toList(),
        ),

        if (isNv) ...[
          const SizedBox(height: 14),
          const Text('Non-Veg Preference', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: ['chicken', 'fish', 'eggs'].map((nv) {
              final sel = _nonVegType == nv;
              return ChoiceChip(
                label: Text(nonVegLabel(nv)),
                selected: sel,
                selectedColor: AppColors.emberLight,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: sel ? AppColors.ember : AppColors.textPrimary,
                ),
                onSelected: (_) => setState(() => _nonVegType = nv),
              );
            }).toList(),
          ),
        ],

        const SizedBox(height: 14),
        const Text('Meal Slot', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 8),
        Row(
          children: [
            _slotChip('lunch', 'Lunch'),
            const SizedBox(width: 8),
            _slotChip('dinner', 'Dinner'),
            const SizedBox(width: 8),
            _slotChip('both', 'Lunch + Dinner'),
          ],
        ),

        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.ember,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _submitting ? null : _openPaymentSheet,
            child: _submitting
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(
                    'Subscribe Now • ₹${price.toInt()}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _slotChip(String key, String label) {
    final sel = _mealSlot == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _mealSlot = key),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: sel ? AppColors.charcoal : AppColors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? AppColors.charcoal : AppColors.border),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: sel ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveCalendarCard(SubscriptionRecord sub) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.vegGreenBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'ACTIVE • ${sub.planType.toUpperCase()}',
                  style: const TextStyle(
                      color: AppColors.vegGreen, fontWeight: FontWeight.w800, fontSize: 11),
                ),
              ),
              const Spacer(),
              Text(
                'Ref: ${sub.paymentRef}',
                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${categoryLabel(sub.category)}${sub.nonVegType != 'none' ? ' • ${nonVegLabel(sub.nonVegType)}' : ''} (${sub.mealSlot.toUpperCase()})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),

          // Hold & Carry Forward Stats
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.creamBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _statCol('Start', sub.startDate),
                _statCol('Held Days', '${sub.heldCount} paused'),
                _statCol('Extended End', sub.effectiveEndDate, highlight: sub.heldCount > 0),
              ],
            ),
          ),

          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Hold & Carry-Forward Calendar',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              if (sub.planType != 'daily')
                const Text(
                  'Tap a day to hold',
                  style: TextStyle(fontSize: 11.5, color: AppColors.ember, fontWeight: FontWeight.w700),
                ),
            ],
          ),
          const SizedBox(height: 10),

          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sub.calendarDays.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 0.85,
            ),
            itemBuilder: (_, idx) {
              final d = sub.calendarDays[idx];
              Color bg = AppColors.creamBg;
              Color fg = AppColors.textPrimary;
              Color border = AppColors.border;

              if (d.state == 'held') {
                bg = AppColors.nonVegRedBg;
                fg = AppColors.nonVegRed;
                border = AppColors.nonVegRed;
              } else if (d.state == 'carried_forward') {
                bg = AppColors.emberLight;
                fg = AppColors.ember;
                border = AppColors.ember;
              } else if (d.state == 'today') {
                bg = AppColors.charcoal;
                fg = Colors.white;
                border = AppColors.charcoal;
              } else if (d.state == 'delivered') {
                bg = AppColors.vegGreenBg;
                fg = AppColors.vegGreen;
                border = AppColors.vegGreen.withOpacity(0.4);
              }

              return GestureDetector(
                onTap: () => _onTapCalendarDay(sub, d),
                child: Container(
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(d.weekday, style: TextStyle(fontSize: 9, color: fg.withOpacity(0.8))),
                      Text(
                        '${d.dayNum}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: fg),
                      ),
                      if (d.isHeld)
                        const Text('HOLD', style: TextStyle(fontSize: 7.5, fontWeight: FontWeight.w800, color: AppColors.nonVegRed))
                      else if (d.isCarriedForward)
                        const Text('+DAY', style: TextStyle(fontSize: 7.5, fontWeight: FontWeight.w800, color: AppColors.ember)),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: const [
              _LegendDot(color: AppColors.charcoal, label: 'Today'),
              _LegendDot(color: AppColors.nonVegRed, label: 'Held (Paused)'),
              _LegendDot(color: AppColors.ember, label: 'Carried Forward'),
              _LegendDot(color: AppColors.vegGreen, label: 'Delivered'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statCol(String label, String value, {bool highlight = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: highlight ? AppColors.ember : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ],
    );
  }
}

class _PlanOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String badge;
  final double price;
  final bool selected;
  final VoidCallback onTap;

  const _PlanOptionCard({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.price,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: selected ? AppColors.emberLight : AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.ember : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.ember : AppColors.warmSurface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '₹${price.toInt()}',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.ember : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
