import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/kitchen_models.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_blue_header.dart';
import 'open_map_picker_screen.dart';

class ProfileScreen extends StatefulWidget {
  final KitchenStore store;
  final VoidCallback? onGoToPlans;
  final VoidCallback? onBack;

  const ProfileScreen({
    super.key,
    required this.store,
    this.onGoToPlans,
    this.onBack,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _holdBusy = false;

  KitchenStore get store => widget.store;

  Future<void> _toggleHoldForDay(CalendarDay day) async {
    setState(() => _holdBusy = true);
    try {
      final msg = await store.toggleHoldDay(day);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.royalBlue),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.nonVegRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _holdBusy = false);
    }
  }

  Future<void> _pickAndHoldDate(SubscriptionRecord sub) async {
    final now = DateTime.now();
    final todayOnly = DateTime(now.year, now.month, now.day);
    final isTodayCutoffPassed = now.hour >= 8;
    final todayIso = DateFormat('yyyy-MM-dd').format(todayOnly);

    final eligibleDays = sub.calendarDays.where((d) {
      final parsed = DateTime.tryParse(d.date);
      if (parsed == null) return false;
      final dOnly = DateTime(parsed.year, parsed.month, parsed.day);
      return !dOnly.isBefore(todayOnly);
    }).toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => AnimatedBuilder(
        animation: store,
        builder: (ctx, _) {
          final liveSub = store.activeSubscription ?? sub;
          final liveDays = liveSub.calendarDays.where((d) {
            final parsed = DateTime.tryParse(d.date);
            if (parsed == null) return false;
            final dOnly = DateTime(parsed.year, parsed.month, parsed.day);
            return !dOnly.isBefore(todayOnly);
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.62,
            minChildSize: 0.42,
            maxChildSize: 0.85,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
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
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Hold Meal Schedule',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            color: AppColors.navyDeep,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: liveSub.planType == 'daily'
                            ? null
                            : () async {
                                final minDate = isTodayCutoffPassed
                                    ? todayOnly.add(const Duration(days: 1))
                                    : todayOnly;
                                final endDate =
                                    DateTime.tryParse(liveSub.effectiveEndDate) ??
                                        todayOnly.add(const Duration(days: 30));
                                final safeMax = endDate.isBefore(minDate) ? minDate : endDate;
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: minDate,
                                  firstDate: minDate,
                                  lastDate: safeMax,
                                );
                                if (picked == null) return;
                                final iso = DateFormat('yyyy-MM-dd').format(picked);
                                final match = liveDays.where((e) => e.date == iso).firstOrNull ??
                                    CalendarDay(
                                      date: iso,
                                      weekday: DateFormat('EEE').format(picked),
                                      dayNum: picked.day,
                                      state: 'scheduled',
                                      isHeld: liveSub.heldDates.contains(iso),
                                      isCarriedForward: false,
                                      canToggleHold: true,
                                    );
                                await _toggleHoldForDay(match);
                              },
                        icon: const Icon(Icons.calendar_month_outlined, size: 18),
                        label: const Text('Calendar'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isTodayCutoffPassed
                        ? 'Today\'s hold closed at 8:00 AM. You can hold any upcoming date before 8:00 AM on that day.'
                        : 'Before 8:00 AM: tap Today or any date to hold your lunch box and carry it forward (+1 day).',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: liveDays.isEmpty
                        ? Center(
                            child: Text(
                              eligibleDays.isEmpty
                                  ? 'No upcoming scheduled dates available in this plan.'
                                  : 'Tap Calendar above to choose a date.',
                              style: const TextStyle(color: AppColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: liveDays.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final day = liveDays[i];
                              final isToday = day.date == todayIso;
                              final lockedToday = isToday && isTodayCutoffPassed;
                              final canTap =
                                  !_holdBusy && liveSub.planType != 'daily' && !lockedToday;

                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: day.isHeld
                                      ? AppColors.skyLight
                                      : AppColors.creamBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: day.isHeld
                                        ? AppColors.royalBlue
                                        : AppColors.border,
                                    width: day.isHeld ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: day.isHeld
                                            ? AppColors.royalBlue
                                            : AppColors.white,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            day.weekday,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w500,
                                              color: day.isHeld
                                                  ? Colors.white.withValues(alpha: 0.85)
                                                  : AppColors.textSecondary,
                                            ),
                                          ),
                                          Text(
                                            '${day.dayNum}',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: day.isHeld
                                                  ? Colors.white
                                                  : AppColors.navyDeep,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isToday ? 'Today (${day.date})' : day.date,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13.5,
                                              color: AppColors.navyDeep,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            day.isHeld
                                                ? 'Held \u2022 Carried forward (+1 day)'
                                                : (lockedToday
                                                    ? 'Cutoff passed (8:00 AM)'
                                                    : 'Scheduled \u2022 Hold before 8:00 AM'),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: lockedToday
                                                  ? AppColors.nonVegRed
                                                  : (day.isHeld
                                                      ? AppColors.royalBlue
                                                      : AppColors.textSecondary),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: day.isHeld
                                            ? AppColors.white
                                            : AppColors.royalBlue,
                                        foregroundColor: day.isHeld
                                            ? AppColors.royalBlue
                                            : Colors.white,
                                        side: day.isHeld
                                            ? const BorderSide(color: AppColors.royalBlue)
                                            : null,
                                        minimumSize: const Size(82, 34),
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                      ),
                                      onPressed: canTap ? () => _toggleHoldForDay(day) : null,
                                      child: Text(
                                        day.isHeld ? 'Resume' : 'Hold',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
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
        },
      ),
    );
  }

  Future<void> _showEditAddressSheet(BuildContext context) async {
    final u = store.user;
    final nameCtrl = TextEditingController(text: u?.name ?? '');
    final addrCtrl = TextEditingController(text: u?.address ?? '');
    final landCtrl = TextEditingController(text: u?.landmark ?? '');
    final pinCtrl = TextEditingController(text: u?.pincode ?? '');
    final notesCtrl = TextEditingController(text: u?.dietaryNotes ?? '');
    double? pickedLat = u?.latitude;
    double? pickedLng = u?.longitude;
    double? pickedDistKm = u?.distanceKm;
    String? mapError;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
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
                const Text(
                  'Edit Delivery Address',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navyDeep,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Delivering within 6 km of Madhapur kitchen (C9XQ+M89, Jai Hind Gandhi Rd).',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.royalBlue,
                      backgroundColor: AppColors.skyLight,
                      side: const BorderSide(color: AppColors.royalBlue),
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final res = await Navigator.of(ctx).push<MapLocationResult>(
                        MaterialPageRoute(
                          builder: (_) => OpenMapPickerScreen(
                            store: store,
                            initialLat: pickedLat,
                            initialLng: pickedLng,
                            initialAddress: addrCtrl.text.trim(),
                          ),
                        ),
                      );
                      if (res == null) return;
                      setSheetState(() {
                        addrCtrl.text = res.address;
                        if (res.landmark.isNotEmpty) landCtrl.text = res.landmark;
                        if (res.pincode.isNotEmpty) pinCtrl.text = res.pincode;
                        pickedLat = res.latitude;
                        pickedLng = res.longitude;
                        pickedDistKm = res.distanceKm;
                        mapError = null;
                      });
                    },
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: Text(
                      pickedDistKm == null
                          ? 'Pick Address on OpenStreetMap (6 km Radius)'
                          : 'Pinned ${pickedDistKm!.toStringAsFixed(2)} km from Madhapur (Tap to Change)',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                if (mapError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    mapError!,
                    style: const TextStyle(
                      color: AppColors.nonVegRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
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
                      backgroundColor: AppColors.royalBlue,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: () async {
                      try {
                        await store.updateProfile(
                          name: nameCtrl.text.trim(),
                          address: addrCtrl.text.trim(),
                          landmark: landCtrl.text.trim(),
                          pincode: pinCtrl.text.trim(),
                          dietaryNotes: notesCtrl.text.trim(),
                          latitude: pickedLat,
                          longitude: pickedLng,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setSheetState(() {
                          mapError = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
                    child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Delivery address updated!'),
          backgroundColor: AppColors.royalBlue,
        ),
      );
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
            style: FilledButton.styleFrom(backgroundColor: AppColors.nonVegRed),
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
            SnackBar(content: Text(e.toString()), backgroundColor: AppColors.nonVegRed),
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
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppColors.navyDeep,
              ),
            ),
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
    final mealsTaken = sub?.deliveredCount ?? 0;
    final mealsHeld = sub?.heldCount ?? 0;
    final planCount = store.subscriptionHistory.isNotEmpty
        ? store.subscriptionHistory.length
        : (sub != null ? 1 : 0);

    final now = DateTime.now();
    final todayIso = DateFormat('yyyy-MM-dd').format(now);
    final isTodayCutoffPassed = now.hour >= 8;
    final todayDay = sub?.calendarDays.where((d) => d.date == todayIso).firstOrNull ??
        CalendarDay(
          date: todayIso,
          weekday: DateFormat('EEE').format(now),
          dayNum: now.day,
          state: sub?.todayIsHeld == true ? 'held' : 'today',
          isHeld: sub?.todayIsHeld == true,
          isCarriedForward: false,
          canToggleHold: sub != null && sub.planType != 'daily' && !isTodayCutoffPassed,
        );

    return Container(
      color: AppColors.creamBg,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Redesigned Curved Royal Blue Profile Banner + Overlapping Stat Capsule
          Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 40),
                child: CurvedBlueHeader(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 74),
                  curveDepthFactor: 0.80,
                  child: Row(
                    children: [
                      if (widget.onBack != null) ...[
                        GestureDetector(
                          onTap: widget.onBack,
                          child: Container(
                            width: 36,
                            height: 36,
                            margin: const EdgeInsets.only(right: 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Container(
                              decoration: const BoxDecoration(
                                color: AppColors.skyLight,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  (user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'M'),
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.navyDeep,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: GestureDetector(
                              onTap: () => _showEditAddressSheet(context),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.2),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.edit_outlined,
                                  size: 14,
                                  color: AppColors.navyDeep,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? 'Guest User',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.phone ?? '',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.80),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.amber.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.amber.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.workspace_premium_rounded,
                                    size: 13,
                                    color: AppColors.amber,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    sub != null
                                        ? '${sub.planType.toUpperCase()} Member'
                                        : 'Premium Member',
                                    style: const TextStyle(
                                      color: Color(0xFFFDE68A),
                                      fontWeight: FontWeight.w500,
                                      fontSize: 11,
                                    ),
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

              // Floating White Stat Capsule Bar overlapping Curved Blue Boundary
              Positioned(
                left: 18,
                right: 18,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.navyDeep.withValues(alpha: 0.10),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      _statColumn(Icons.restaurant_rounded, '$mealsTaken', 'Meals Taken'),
                      Container(width: 1, height: 38, color: AppColors.border),
                      _statColumn(Icons.calendar_month_rounded, '$planCount', 'Plans'),
                      Container(width: 1, height: 38, color: AppColors.border),
                      _statColumn(Icons.pause_circle_outline_rounded, '$mealsHeld', 'Held Meals'),
                    ],
                  ),
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Active Plan & Menu Card (shown directly above Hold Meal)
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: sub != null ? AppColors.royalBlue.withValues(alpha: 0.45) : AppColors.border,
                      width: sub != null ? 1.4 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.navyDeep.withValues(alpha: 0.05),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: sub == null
                      ? Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: const [
                                  Text(
                                    'No Active Plan',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.navyDeep,
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'Subscribe to Daily, Weekly, or Monthly meals for 1:00 PM lunch delivery.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.royalBlue,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                              ),
                              onPressed: widget.onGoToPlans,
                              child: const Text('Plans', style: TextStyle(fontSize: 12.5)),
                            ),
                          ],
                        )
                      : Builder(
                          builder: (_) {
                            final fallbackMenu = store.menuFor(
                              sub.category,
                              sub.nonVegType == 'none' ? 'chicken' : sub.nonVegType,
                            );
                            final menuTitle = (sub.menuTitle?.isNotEmpty == true)
                                ? sub.menuTitle!
                                : (fallbackMenu?.title ?? categoryLabel(sub.category));
                            final menuItems = sub.menuItems.isNotEmpty
                                ? sub.menuItems
                                : (fallbackMenu?.items ?? const <String>[]);
                            final catTxt = categoryLabel(sub.category) +
                                (sub.nonVegType != 'none' ? ' • ${sub.nonVegType.toUpperCase()}' : '');

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [AppColors.navyDeep, AppColors.royalBlue],
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: AppColors.amber,
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              'ACTIVE • ${sub.planType.toUpperCase()}',
                                              style: const TextStyle(
                                                color: AppColors.navyDeep,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            '${sub.remainingMeals} meals left',
                                            style: const TextStyle(
                                              color: Color(0xFFFDE68A),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        '$catTxt — $menuTitle',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'From: ${sub.startDate}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: Text(
                                                'To: ${sub.effectiveEndDate}',
                                                textAlign: TextAlign.right,
                                                style: const TextStyle(
                                                  color: Color(0xFFFDE68A),
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (menuItems.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  const Text(
                                    'Menu Includes:',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.navyDeep,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: menuItems
                                        .map(
                                          (item) => Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: AppColors.skyLight,
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              item,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.royalBlue,
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                ),

                // Hold Meal Card (Hold today or selected date before 8:00 AM)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.border),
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
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.skyLight,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.pause_circle_outline_rounded,
                              color: AppColors.royalBlue,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 11),
                          const Expanded(
                            child: Text(
                              'Hold Meal',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.navyDeep,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.skyLight,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Before 8:00 AM',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.royalBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        sub == null
                            ? 'Activate a Weekly or Monthly plan above to hold Today or any upcoming date before 8:00 AM.'
                            : (sub.planType == 'daily'
                                ? 'Your active plan is Daily Trial (1 day). Switch to Weekly or Monthly to hold meals (+1 day carry-forward).'
                                : (todayDay.isHeld
                                    ? 'Today\'s meal is on Hold and carried forward. Plan ends ${sub.effectiveEndDate}.'
                                    : (isTodayCutoffPassed
                                        ? 'Today\'s hold closed at 8:00 AM. You can hold upcoming dates before 8:00 AM.'
                                        : 'Hold today\'s lunch or pick a future date before 8:00 AM to carry forward.'))),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.royalBlue,
                                side: const BorderSide(color: AppColors.royalBlue),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              onPressed: (_holdBusy ||
                                      sub == null ||
                                      sub.planType == 'daily' ||
                                      isTodayCutoffPassed)
                                  ? null
                                  : () => _toggleHoldForDay(todayDay),
                              icon: Icon(
                                todayDay.isHeld
                                    ? Icons.play_arrow_rounded
                                    : Icons.pause_rounded,
                                size: 16,
                              ),
                              label: Text(
                                (sub == null || sub.planType == 'daily')
                                    ? 'Hold Today'
                                    : (isTodayCutoffPassed
                                        ? 'Today (>8 AM)'
                                        : (todayDay.isHeld ? 'Resume Today' : 'Hold Today')),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.royalBlue,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              onPressed: (_holdBusy || sub == null || sub.planType == 'daily')
                                  ? null
                                  : () => _pickAndHoldDate(sub),
                              icon: const Icon(Icons.date_range_rounded, size: 16),
                              label: const Text(
                                'Select Date',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (sub == null || sub.planType == 'daily') ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 40,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.royalBlue,
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            onPressed: widget.onGoToPlans,
                            child: Text(
                              sub == null
                                  ? 'Explore Weekly & Monthly Plans'
                                  : 'Upgrade to Weekly / Monthly to Hold',
                              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12.5),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Delivery Address & Kitchen Radius Status Card (mirrors Web /profile)
                Container(
                  padding: const EdgeInsets.all(15),
                  margin: const EdgeInsets.only(bottom: 14),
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
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.skyLight,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.location_on_outlined,
                              color: AppColors.royalBlue,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Delivery Location & Zone',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.navyDeep,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _showEditAddressSheet(context),
                            child: const Text(
                              'Edit / Map',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.royalBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (user?.address.isNotEmpty == true)
                            ? user!.address
                            : 'Tap Edit / Map to pin your delivery address on OpenStreetMap.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Builder(
                        builder: (_) {
                          final distKm = user?.distanceKm;
                          final outOfZone = distKm != null &&
                              store.liveRestrictionEnabled &&
                              distKm > store.liveDeliveryRadiusKm;
                          final label = distKm == null
                              ? 'Madhapur Kitchen • ${store.liveDeliveryRadiusKm.toStringAsFixed(0)} km delivery radius'
                              : (outOfZone
                                  ? store.comingSoonMessageForLiveZone(distKm)
                                  : 'Within ${store.liveDeliveryRadiusKm.toStringAsFixed(0)} km zone (${distKm.toStringAsFixed(2)} km from kitchen)');
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: outOfZone ? AppColors.nonVegRedBg : const Color(0xFFE8F6EE),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: outOfZone ? AppColors.nonVegRed : const Color(0xFF15803D),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // Grouped Clean Profile Card
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      _styledMenuRow(
                        icon: Icons.calendar_today_outlined,
                        title: 'My Plans',
                        onTap: widget.onGoToPlans,
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      _styledMenuRow(
                        icon: Icons.location_on_outlined,
                        title: 'Address Book',
                        onTap: () => _showEditAddressSheet(context),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      _styledMenuRow(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Privacy Policy',
                        onTap: () => _showInfoSheet(context, 'Privacy Policy', [
                          'Your name, mobile number, and delivery address are used strictly for fresh 1:00 PM tiffin delivery and OTP verification.',
                          'Payment references are stored securely on our kitchen server without retaining raw card credentials.',
                          'You may permanently delete your account and associated personal details anytime from this screen.',
                        ]),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      _styledMenuRow(
                        icon: Icons.support_agent_outlined,
                        title: 'Help & Support',
                        onTap: () => _showInfoSheet(context, 'Help & Support', [
                          'Daily Lunch Window: Freshly cooked meals are delivered hot by 1:00 PM.',
                          'Hold Meal Rule: Hold today or an upcoming meal before 8:00 AM of that day.',
                          'Add-Ons Window: Extra sides & protein add-ons can be ordered daily between 8:00 AM and 11:00 AM.',
                          'Subscription Support: Reach our kitchen desk at support@threemonkeys.kitchen.',
                          'Kitchen Address: ${KitchenStore.kitchenAddress} (6 km Delivery Radius).',
                        ]),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      _styledMenuRow(
                        icon: Icons.info_outline_rounded,
                        title: 'About Three Monkeys',
                        onTap: () => _showInfoSheet(context, 'About Three Monkeys', [
                          'Three Monkeys \u2014 ${AppTheme.brandTagline}.',
                          'Freshly prepared Pure Veg, Non-Veg (Chicken, Fresh Fish, Eggs), and Macro-Tracked Gym meals cooked each morning with zero preservatives.',
                        ]),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Account Session Actions Card
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      _styledMenuRow(
                        icon: Icons.logout_rounded,
                        title: 'Logout',
                        onTap: store.logout,
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      _styledMenuRow(
                        icon: Icons.delete_outline_rounded,
                        title: 'Delete Account',
                        iconColor: AppColors.nonVegRed,
                        titleColor: AppColors.nonVegRed,
                        badgeBg: AppColors.nonVegRedBg,
                        onTap: () => _confirmDeleteAccount(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statColumn(IconData icon, String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 19, color: AppColors.royalBlue),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 17,
              color: AppColors.navyDeep,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _styledMenuRow({
    required IconData icon,
    required String title,
    required VoidCallback? onTap,
    Color iconColor = AppColors.royalBlue,
    Color titleColor = AppColors.navyDeep,
    Color badgeBg = AppColors.skyLight,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 14.5,
                  color: titleColor,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary.withValues(alpha: 0.65),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
