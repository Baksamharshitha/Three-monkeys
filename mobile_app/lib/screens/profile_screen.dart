import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/kitchen_models.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';

class ProfileScreen extends StatelessWidget {
  final KitchenStore store;
  final VoidCallback? onGoToPlans;

  const ProfileScreen({
    super.key,
    required this.store,
    this.onGoToPlans,
  });

  Future<void> _showEditAddressSheet(BuildContext context) async {
    final u = store.user;
    final nameCtrl = TextEditingController(text: u?.name ?? '');
    final addrCtrl = TextEditingController(text: u?.address ?? '');
    final landCtrl = TextEditingController(text: u?.landmark ?? '');
    final pinCtrl = TextEditingController(text: u?.pincode ?? '');
    final notesCtrl = TextEditingController(text: u?.dietaryNotes ?? '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          18,
          22,
          MediaQuery.of(ctx).viewInsets.bottom + 26,
        ),
        child: SingleChildScrollView(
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
              const Text('Edit Delivery Address',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
              const SizedBox(height: 10),
              TextField(
                controller: addrCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Delivery Address'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(controller: landCtrl, decoration: const InputDecoration(labelText: 'Landmark')),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(controller: pinCtrl, decoration: const InputDecoration(labelText: 'Pincode')),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Chef / Spice Notes'),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: () async {
                    await store.updateProfile(
                      name: nameCtrl.text.trim(),
                      address: addrCtrl.text.trim(),
                      landmark: landCtrl.text.trim(),
                      pincode: pinCtrl.text.trim(),
                      dietaryNotes: notesCtrl.text.trim(),
                    );
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  },
                  child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Delivery address updated!'),
          backgroundColor: AppColors.emerald,
        ),
      );
    }
  }

  Future<void> _holdMealFromProfile(
      BuildContext context, SubscriptionRecord sub, String dateStr) async {
    final matching = sub.calendarDays.where((d) => d.date == dateStr).toList();
    if (matching.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That date is outside your active plan window.')),
      );
      return;
    }
    try {
      final msg = await store.toggleHoldDay(matching.first);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.emerald),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.coral,
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account?'),
        content: const Text(
          'This will permanently remove your Three Monkeys profile, delivery address, and meal subscription history.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.coral),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Account'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await store.deleteAccount();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: AppColors.coral),
          );
        }
      }
    }
  }

  void _showInfoSheet(BuildContext context, String title, List<String> lines) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 16),
            Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            ...lines.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  line,
                  style: const TextStyle(fontSize: 13.5, height: 1.48, color: AppColors.textSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = store.user;
    final sub = store.activeSubscription;
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final tomorrowStr = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 1)));

    final mealsTaken = sub?.deliveredCount ?? 0;
    final mealsHeld = sub?.heldCount ?? 0;
    final mealsRemaining = sub?.remainingMeals ?? 0;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // 1. Emerald Curved Profile Header with Circular Avatar (matches Pinterest pin!)
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 62),
              decoration: const BoxDecoration(
                color: AppColors.emerald,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(34)),
              ),
              child: Column(
                children: [
                  const Text(
                    'My Profile',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppTheme.brandTagline,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: -38,
              child: Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: AppColors.warmCream,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        (user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'M'),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: AppColors.emerald,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 48),

        // User Name, Phone & Address Summary
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Text(
                user?.name ?? 'Subscriber',
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.verified_rounded, size: 15, color: AppColors.emerald),
                  const SizedBox(width: 5),
                  Text(
                    user?.phone ?? '',
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Delivery Address Pill Card
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.warmCream,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: AppColors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.location_on_rounded, color: AppColors.emerald, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Delivery Address',
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            '${user?.address ?? ''}${user?.pincode.isNotEmpty == true ? ' • ${user!.pincode}' : ''}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _showEditAddressSheet(context),
                      icon: const Icon(Icons.edit_outlined, color: AppColors.emerald, size: 20),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 2. Meals Taken & Hold Meals Card (Clear Pattern)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Meals & Holds',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        if (sub != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.emeraldLight,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              sub.planType.toUpperCase(),
                              style: const TextStyle(
                                color: AppColors.emerald,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _mealStatBox('Meals Taken', '$mealsTaken', AppColors.emerald, AppColors.emeraldLight),
                        const SizedBox(width: 8),
                        _mealStatBox('Held Meals', '$mealsHeld', AppColors.coral, AppColors.coralLight),
                        const SizedBox(width: 8),
                        _mealStatBox('Remaining', '$mealsRemaining', AppColors.textPrimary, AppColors.warmCream),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (sub == null)
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                          ),
                          onPressed: onGoToPlans,
                          child: const Text('Start a Meal Plan', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      )
                    else if (sub.planType == 'daily')
                      const Text(
                        'Daily Trial active. Switch to Weekly or Monthly to pause meals & carry forward.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      )
                    else ...[
                      const Text(
                        'Hold / Pause Meal (Auto-carries forward):',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: sub.todayIsHeld ? AppColors.emerald : AppColors.coral,
                                side: BorderSide(
                                  color: sub.todayIsHeld ? AppColors.emerald : AppColors.coral,
                                ),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                              ),
                              onPressed: () => _holdMealFromProfile(context, sub, todayStr),
                              icon: Icon(
                                sub.todayIsHeld ? Icons.play_circle_outline : Icons.pause_circle_outline,
                                size: 17,
                              ),
                              label: Text(
                                sub.todayIsHeld ? 'Resume Today' : 'Hold Today',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.emerald,
                                side: const BorderSide(color: AppColors.emerald),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                              ),
                              onPressed: () => _holdMealFromProfile(context, sub, tomorrowStr),
                              icon: const Icon(Icons.event_busy_outlined, size: 17),
                              label: Text(
                                sub.heldDates.contains(tomorrowStr) ? 'Resume Tmrw' : 'Hold Tomorrow',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (sub.heldDates.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Paused: ${sub.heldDates.join(', ')} • Extended to ${sub.effectiveEndDate}',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 3. Clean Grouped Settings Pattern (NO Admin!)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Support & Legal',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _PatternRow(
                      icon: Icons.privacy_tip_outlined,
                      title: 'Privacy Policy',
                      subtitle: 'How we protect your phone & address',
                      onTap: () => _showInfoSheet(context, 'Privacy Policy', [
                        '1. Data Used: Three Monkeys collects only your Name, verified Phone Number, and Delivery Address to prepare and deliver your daily meals.',
                        '2. Security: Phone verification uses OTP and payments never store raw card credentials.',
                        '3. Control: You can edit your address or permanently delete your account anytime from this Profile tab.',
                      ]),
                    ),
                    const Divider(height: 1, indent: 60),
                    _PatternRow(
                      icon: Icons.help_outline_rounded,
                      title: 'Help & Support',
                      subtitle: 'FAQs on holds, 11 AM add-on cutoff & delivery',
                      onTap: () => _showInfoSheet(context, 'Help & Kitchen Support', [
                        '• Meal Holds: Weekly & Monthly subscribers can hold any upcoming day. Held meals automatically extend your subscription end date.',
                        '• Add-Ons Cutoff: Extra protein & sides are exclusively for active subscribers and must be booked & paid before 11:00 AM.',
                        '• Daily Menu Time: Scheduled morning menus go live at 8:00 AM.',
                        '• Kitchen Support: +91 80 4123 9900 (7:00 AM – 10:00 PM)',
                      ]),
                    ),
                    const Divider(height: 1, indent: 60),
                    _PatternRow(
                      icon: Icons.info_outline_rounded,
                      title: 'About Three Monkeys',
                      subtitle: AppTheme.brandTagline,
                      onTap: () => _showInfoSheet(context, 'About Three Monkeys', [
                        '“${AppTheme.brandTagline}”',
                        'Three Monkeys crafts homestyle Pure Veg, Non-Veg (Chicken, Fresh Fish, Eggs), and macro-weighed Gym Veg & Gym Non-Veg meals prepared fresh daily.',
                        'Version 1.0.0 • Package: com.threemonkeys.three_monkeys',
                      ]),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _PatternRow(
                      icon: Icons.logout_rounded,
                      title: 'Sign Out',
                      subtitle: 'Switch phone number or log out',
                      onTap: store.logout,
                    ),
                    const Divider(height: 1, indent: 60),
                    _PatternRow(
                      icon: Icons.delete_forever_outlined,
                      title: 'Delete Account',
                      subtitle: 'Permanently delete your profile & history',
                      isDanger: true,
                      onTap: () => _confirmDeleteAccount(context),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),
            ],
          ),
        ),
      ],
    );
  }

  Widget _mealStatBox(String label, String val, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(val, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatternRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isDanger;

  const _PatternRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isDanger ? AppColors.coral : AppColors.emerald;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: isDanger ? AppColors.coralLight : AppColors.warmCream,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: accent, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 14,
          color: isDanger ? AppColors.coral : AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: isDanger ? AppColors.coral : AppColors.textSecondary),
      onTap: onTap,
    );
  }
}
