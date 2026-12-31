import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../models/kitchen_models.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_blue_header.dart';
import '../widgets/food_serving_animations.dart';

class SubscriptionScreen extends StatefulWidget {
  final KitchenStore store;
  final VoidCallback? onBack;
  const SubscriptionScreen({super.key, required this.store, this.onBack});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  // No plan auto-selected when opening Plans screen
  String? _planType;
  late String _category;
  late String _nonVegType;
  DateTime? _startDate;
  bool _submitting = false;
  Razorpay? _razorpay;
  String? _pendingPlanType;
  String? _pendingCategory;
  String? _pendingNonVegType;
  String? _pendingStartDate;

  DateTime get _todayOnly {
    final now = widget.store.currentKitchenTime;
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get _tomorrowOnly => _todayOnly.add(const Duration(days: 1));
  DateTime get _dayAfterOnly => _todayOnly.add(const Duration(days: 2));

  bool get _canBookDailyToday => widget.store.currentKitchenTime.hour < 10;

  DateTime get _minAllowedDate =>
      _canBookDailyToday ? _todayOnly : _tomorrowOnly;

  DateTime get _effectiveStartDate {
    final minD = _minAllowedDate;
    final cur = _startDate;
    if (cur == null || cur.isBefore(minD)) return minD;
    return cur;
  }

  void _selectPlanTier(String planKey) {
    setState(() {
      _planType = planKey;
      final minD = _minAllowedDate;
      if (_startDate == null || _startDate!.isBefore(minD)) {
        _startDate = minD;
      }
    });
  }

  Future<void> _pickPlanStartDate() async {
    final minD = _minAllowedDate;
    final initial = _effectiveStartDate.isBefore(minD) ? minD : _effectiveStartDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minD,
      lastDate: _todayOnly.add(const Duration(days: 60)),
    );
    if (picked != null && mounted) {
      setState(() {
        _startDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _category = widget.store.selectedCategory;
    _nonVegType = widget.store.selectedNonVegType;
    if (_nonVegType == 'none') _nonVegType = 'chicken';
    try {
      _razorpay = Razorpay()
        ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _handleRazorpaySuccess)
        ..on(Razorpay.EVENT_PAYMENT_ERROR, _handleRazorpayError)
        ..on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    } catch (_) {}
  }

  @override
  void dispose() {
    _razorpay?.clear();
    super.dispose();
  }

  Future<void> _handleRazorpaySuccess(PaymentSuccessResponse response) async {
    final plan = _pendingPlanType;
    final cat = _pendingCategory;
    final nv = _pendingNonVegType ?? 'none';
    final startIso = _pendingStartDate;
    if (plan == null || cat == null || startIso == null) {
      if (mounted) setState(() => _submitting = false);
      return;
    }
    try {
      await widget.store.verifyRazorpayPayment(
        orderId: response.orderId ?? '',
        paymentId: response.paymentId ?? '',
        signature: response.signature ?? '',
        orderType: 'subscription',
        planType: plan,
        category: cat,
        nonVegType: nv,
        mealSlot: 'lunch',
        startDate: startIso,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Payment verified! Subscription active starting $startIso (1:00 PM).'),
            backgroundColor: AppColors.royalBlue,
          ),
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
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _handleRazorpayError(PaymentFailureResponse response) {
    if (!mounted) return;
    setState(() => _submitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(response.message ?? 'Payment cancelled or failed.'),
        backgroundColor: AppColors.nonVegRed,
      ),
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (!mounted) return;
    setState(() => _submitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('External wallet selected: ${response.walletName ?? ''}'),
        backgroundColor: AppColors.royalBlue,
      ),
    );
  }

  Future<void> _openPaymentSheet() async {
    final chosenPlan = _planType;
    if (chosenPlan == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a Daily, Weekly, or Monthly plan first.'),
          backgroundColor: AppColors.royalBlue,
        ),
      );
      return;
    }

    try {
      widget.store.ensureUserInZoneOrThrow();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.nonVegRed,
        ),
      );
      return;
    }

    final chosenStartDate = _effectiveStartDate;
    final chosenStartIso = DateFormat('yyyy-MM-dd').format(chosenStartDate);
    if (chosenStartIso == DateFormat('yyyy-MM-dd').format(_todayOnly) &&
        !_canBookDailyToday) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Today is closed after 10:00 AM for all plans. Please select an upcoming date.'),
          backgroundColor: AppColors.nonVegRed,
        ),
      );
      return;
    }

    final price = widget.store.computePlanPrice(chosenPlan, _category, 'lunch');
    final proceed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 30),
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
              'Confirm Plan Membership',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppColors.navyDeep,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${chosenPlan.toUpperCase()} \u2022 ${categoryLabel(_category)}${(_category == 'non_veg' || _category == 'gym_non_veg') ? ' (${nonVegLabel(_nonVegType)})' : ''} \u2022 $chosenStartIso \u2022 1:00 PM Lunch',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: AppColors.creamBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Payable', style: TextStyle(fontWeight: FontWeight.w500)),
                  Text(
                    '\u20B9${price.toInt()}',
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w600,
                      color: AppColors.royalBlue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.skyLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_user_outlined, size: 17, color: AppColors.royalBlue),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Secured by Razorpay Checkout (UPI, Cards, Wallets & Netbanking)',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.navyDeep),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.royalBlue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  'Pay \u20B9${price.toInt()} with Razorpay',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (proceed != true) return;
    setState(() => _submitting = true);
    try {
      final nv = (_category == 'non_veg' || _category == 'gym_non_veg') ? _nonVegType : 'none';
      _pendingPlanType = chosenPlan;
      _pendingCategory = _category;
      _pendingNonVegType = nv;
      _pendingStartDate = chosenStartIso;

      final order = await widget.store.createRazorpayOrder(
        orderType: 'subscription',
        planType: chosenPlan,
        category: _category,
        nonVegType: nv,
        mealSlot: 'lunch',
        startDate: chosenStartIso,
      );

      final u = widget.store.user;
      _razorpay?.open({
        'key': order['key_id'],
        'amount': order['amount'],
        'currency': order['currency'] ?? 'INR',
        'name': 'Three Monkeys Cloud Kitchen',
        'description': '${categoryLabel(_category)} • ${chosenPlan.toUpperCase()} ($chosenStartIso)',
        'order_id': order['order_id'],
        'prefill': {
          'name': u?.name ?? '',
          'contact': u?.phone ?? '',
        },
        'theme': {'color': '#0B4394'},
      });
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.nonVegRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = widget.store.activeSubscription;
    final selectedPlan = _planType;
    final price = selectedPlan != null
        ? widget.store.computePlanPrice(selectedPlan, _category, 'lunch')
        : null;
    final isNv = _category == 'non_veg' || _category == 'gym_non_veg';

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // Curved Royal Blue Top Header (removed ROYAL TIFFIN MEMBERSHIP line)
        CurvedBlueHeader(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 38),
          curveDepthFactor: 0.78,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Curated Meal Plans',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Fresh bachelor flavours prepared every morning and delivered at 1:00 PM.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.80),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w400,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const RisingSteamOverlay(width: 34, height: 26, color: Colors.white),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Compact Existing Active Plan Card
              if (sub != null) ...[
                PlatedEntrance(child: _buildCompactActiveCard(sub)),
                const SizedBox(height: 16),
                const Text(
                  'Switch or Choose Plan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navyDeep,
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Plan Tier Cards — NO pre-selection, selected state shows blue border outline only
              PlatedEntrance(
                delayMs: 50,
                child: _PlanTierCard(
                  title: 'Daily Trial',
                  subtitle: '1 Day \u2022 Experience our signature lunch plate',
                  badge: '1 Day',
                  price: widget.store.computePlanPrice('daily', _category, 'lunch'),
                  days: 1,
                  selected: _planType == 'daily',
                  onTap: () => _selectPlanTier('daily'),
                ),
              ),
              const SizedBox(height: 10),
              PlatedEntrance(
                delayMs: 100,
                child: _PlanTierCard(
                  title: 'Weekly Flex',
                  subtitle: '7 Days \u2022 Curated rotating traditional menus',
                  badge: 'Most Popular',
                  price: widget.store.computePlanPrice('weekly', _category, 'lunch'),
                  days: 7,
                  selected: _planType == 'weekly',
                  onTap: () => _selectPlanTier('weekly'),
                ),
              ),
              const SizedBox(height: 10),
              PlatedEntrance(
                delayMs: 150,
                child: _PlanTierCard(
                  title: 'Monthly Pro',
                  subtitle: '30 Days \u2022 Lowest per-meal membership rate',
                  badge: 'Best Value',
                  price: widget.store.computePlanPrice('monthly', _category, 'lunch'),
                  days: 30,
                  selected: _planType == 'monthly',
                  onTap: () => _selectPlanTier('monthly'),
                ),
              ),

              const SizedBox(height: 14),
              const Text(
                'Select Cuisine Preference',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: AppColors.navyDeep,
                ),
              ),
              const SizedBox(height: 8),

              // Tighter 2x2 Cuisine Grid (explicit padding: EdgeInsets.zero eliminates top gap)
              GridView.count(
                padding: EdgeInsets.zero,
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.75,
                children: ['veg', 'non_veg', 'gym_veg', 'gym_non_veg'].map((c) {
                  final sel = _category == c;
                  final isNvCat = c == 'non_veg' || c == 'gym_non_veg';
                  return GestureDetector(
                    onTap: () => setState(() => _category = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: sel ? AppColors.royalBlue : AppColors.border,
                          width: sel ? 1.8 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: isNvCat ? AppColors.nonVegRed : AppColors.vegGreen,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              categoryLabel(c),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                                fontSize: 13,
                                color: sel ? AppColors.royalBlue : AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (sel)
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: AppColors.royalBlue,
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),

              if (isNv) ...[
                const SizedBox(height: 12),
                const Text(
                  'Protein Choice',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: AppColors.navyDeep,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: ['chicken', 'eggs'].map((nv) {
                    final sel = _nonVegType == nv;
                    final label = nv == 'chicken' ? '\u{1F357} Chicken' : '\u{1F95A} Eggs';
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: nv == 'eggs' ? 0 : 10),
                        child: GestureDetector(
                          onTap: () => setState(() => _nonVegType = nv),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: sel ? AppColors.royalBlue : AppColors.border,
                                width: sel ? 1.8 : 1,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 12.5,
                                  color: sel ? AppColors.royalBlue : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],

              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selectedPlan != null ? AppColors.royalBlue : AppColors.border,
                    width: selectedPlan != null ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Select Plan Start Date',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14.5,
                              color: AppColors.navyDeep,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: _canBookDailyToday
                                ? AppColors.vegGreen.withValues(alpha: 0.12)
                                : AppColors.nonVegRed.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            _canBookDailyToday
                                ? '12 AM – 10 AM Open'
                                : 'Today Blocked >10 AM',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _canBookDailyToday ? AppColors.vegGreen : AppColors.nonVegRed,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _canBookDailyToday
                          ? 'Booking between 12:00 AM and 10:00 AM — select Today or an upcoming date.'
                          : 'Today is closed after 10:00 AM for 1:00 PM lunch across Daily, Weekly & Monthly plans. Select Tomorrow or an upcoming date.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: !_canBookDailyToday
                                ? null
                                : () => setState(() => _startDate = _todayOnly),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                              decoration: BoxDecoration(
                                color: !_canBookDailyToday
                                    ? const Color(0xFFF1F5F9)
                                    : (_effectiveStartDate == _todayOnly
                                        ? AppColors.royalBlue
                                        : AppColors.white),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: !_canBookDailyToday
                                      ? AppColors.border
                                      : AppColors.royalBlue,
                                  width: _effectiveStartDate == _todayOnly ? 1.8 : 1.1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          !_canBookDailyToday ? 'Today Closed' : 'Today',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: !_canBookDailyToday
                                                ? AppColors.textSecondary
                                                : (_effectiveStartDate == _todayOnly
                                                    ? Colors.white
                                                    : AppColors.navyDeep),
                                          ),
                                        ),
                                      ),
                                      if (_effectiveStartDate == _todayOnly && _canBookDailyToday)
                                        const Icon(Icons.check_circle_rounded, size: 16, color: Colors.white),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    DateFormat('EEE, dd MMM').format(_todayOnly),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: !_canBookDailyToday
                                          ? AppColors.textSecondary
                                          : (_effectiveStartDate == _todayOnly
                                              ? Colors.white.withValues(alpha: 0.88)
                                              : AppColors.textSecondary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() => _startDate = _tomorrowOnly),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                              decoration: BoxDecoration(
                                color: _effectiveStartDate == _tomorrowOnly
                                    ? AppColors.royalBlue
                                    : AppColors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.royalBlue,
                                  width: _effectiveStartDate == _tomorrowOnly ? 1.8 : 1.1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Tomorrow',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: _effectiveStartDate == _tomorrowOnly
                                                ? Colors.white
                                                : AppColors.navyDeep,
                                          ),
                                        ),
                                      ),
                                      if (_effectiveStartDate == _tomorrowOnly)
                                        const Icon(Icons.check_circle_rounded, size: 16, color: Colors.white),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    DateFormat('EEE, dd MMM').format(_tomorrowOnly),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: _effectiveStartDate == _tomorrowOnly
                                          ? Colors.white.withValues(alpha: 0.88)
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: _effectiveStartDate == _dayAfterOnly
                                ? AppColors.royalBlue
                                : AppColors.white,
                            foregroundColor: _effectiveStartDate == _dayAfterOnly
                                ? Colors.white
                                : AppColors.navyDeep,
                            side: BorderSide(
                              color: _effectiveStartDate == _dayAfterOnly
                                  ? AppColors.royalBlue
                                  : AppColors.border,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => setState(() => _startDate = _dayAfterOnly),
                          child: Text(
                            DateFormat('EEE, dd MMM').format(_dayAfterOnly),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppColors.skyLight,
                              foregroundColor: AppColors.royalBlue,
                              side: const BorderSide(color: AppColors.royalBlue),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _pickPlanStartDate,
                            icon: const Icon(Icons.date_range_rounded, size: 16),
                            label: Text(
                              'Pick Date • ${DateFormat('dd MMM').format(_effectiveStartDate)}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              if (price != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.navyDeep, AppColors.royalBlue],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ORDER SUMMARY',
                        style: TextStyle(
                          color: Color(0xFFFDE68A),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${selectedPlan!.toUpperCase()} • ${categoryLabel(_category)}${isNv ? ' (${nonVegLabel(_nonVegType)})' : ''}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '₹${price.toInt()}',
                            style: const TextStyle(
                              color: Color(0xFFFDE68A),
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Starts ${DateFormat('yyyy-MM-dd').format(_effectiveStartDate)} • 1:00 PM • Secured by Razorpay',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.skyLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 17, color: AppColors.royalBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Lunch Delivery \u2022 Arrives hot & fresh daily at 1:00 PM',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.royalBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: price != null ? AppColors.royalBlue : AppColors.navyDeep.withValues(alpha: 0.45),
                    elevation: price != null ? 5 : 0,
                    shadowColor: AppColors.royalBlue.withValues(alpha: 0.25),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: _submitting ? null : _openPaymentSheet,
                  child: _submitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              price != null
                                  ? 'Subscribe Now \u2022 \u20B9${price.toInt()}'
                                  : 'Select a Plan Above',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                            ),
                            if (price != null) ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded, size: 17, color: AppColors.amber),
                            ],
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactActiveCard(SubscriptionRecord sub) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.royalBlue, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyDeep.withValues(alpha: 0.06),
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
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.royalBlue,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'ACTIVE \u2022 ${sub.planType.toUpperCase()}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${categoryLabel(sub.category)}${sub.nonVegType != 'none' ? ' \u2022 ${nonVegLabel(sub.nonVegType)}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navyDeep,
                  ),
                ),
              ),
              const Text(
                '1:00 PM',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.creamBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Start: ${sub.startDate}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.navyDeep,
                  ),
                ),
                Container(width: 1, height: 14, color: AppColors.border),
                Text(
                  'End: ${sub.effectiveEndDate}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.royalBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanTierCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String badge;
  final double price;
  final int days;
  final bool selected;
  final VoidCallback onTap;

  const _PlanTierCard({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.price,
    required this.days,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final perMeal = (price / days).round();

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.royalBlue : AppColors.border,
            width: selected ? 2.0 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: (selected ? AppColors.royalBlue : Colors.black)
                  .withValues(alpha: selected ? 0.10 : 0.03),
              blurRadius: selected ? 14 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 21,
              height: 21,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? AppColors.royalBlue : Colors.transparent,
                border: Border.all(
                  color: selected ? AppColors.royalBlue : AppColors.border,
                  width: 1.8,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          color: AppColors.navyDeep,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.skyLight,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badge,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.royalBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '\u20B9${price.toInt()}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 19,
                    color: AppColors.royalBlue,
                  ),
                ),
                Text(
                  '\u20B9$perMeal / meal',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
